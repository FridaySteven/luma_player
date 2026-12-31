import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/features/library/data/device_library.dart';
import 'package:luma_player/features/library/domain/local_video.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.nativevideo.luma/library');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late DeviceLibrary library;
  late List<XFile> choices;
  late List<MethodCall> calls;
  Future<Object?> Function(MethodCall)? respond;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('luma_check_');
    choices = [];
    calls = [];
    library = DeviceLibrary(
      documents: () async => root,
      temporary: () => Directory('${root.path}/cache').create(),
      picker: () async => choices,
    );
    respond = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return respond?.call(call);
    });
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await library.close();
    await root.delete(recursive: true);
  });

  test(
    'a read grant forwards only the current view identity and copy metadata',
    () async {
      const video = LocalVideo(
        id: 'view:abc',
        name: 'movie.mkv',
        addedMs: 0,
        durationMs: 0,
        bytes: 96222521,
      );
      respond = (call) async {
        expect(call.method, 'resolve');
        expect(call.arguments, {
          'id': 'view:abc',
          'name': 'movie.mkv',
          'bytes': 96222521,
          'probe': false,
          'download': false,
        });
        throw PlatformException(code: 'storage');
      };
      await expectLater(library.resolve(video), throwsA(MediaProblem.storage));
      expect(calls, hasLength(1));
    },
  );

  test(
    'Pages carry a single snapshot revision and ignore malformed rows',
    () async {
      respond = (call) async {
        switch (call.method) {
          case 'access':
            return 'initial';
          case 'request':
            return 'limited';
          case 'begin':
            return {'count': 170, 'revision': 78};
          case 'page':
            final args = call.arguments as Map;
            expect(args['revision'], 78);
            expect(args['limit'], 160);
            final start = args['start'] as int;
            return [
              for (var i = start; i < start + 160 && i < 170; i++)
                {
                  'id': 'app:$i',
                  'name': '$i.mp4',
                  'duration': 45000,
                  'height': 720,
                  'width': 1280,
                  'bytes': -1,
                },
              null,
              {'id': 'missing name'},
            ];
        }
        return null;
      };
      expect(await library.access(), LibraryAccess.initial);
      expect(await library.access(request: true), LibraryAccess.limited);
      final batches = await library.scan(LibraryAccess.limited).toList();
      expect(batches.map((b) => b.items.length), [160, 10]);
      expect(batches.last.items.last.id, 'app:169');
      expect(batches.first.items.first.bytes, 0);
      expect(calls.where((c) => c.method == 'begin').length, 1);
    },
  );

  test(
    'Gallery appears before import probes, with incremental private rows',
    () async {
      final dir = await Directory('${root.path}/Movies').create();
      for (var i = 0; i < 15; i++) {
        await File('${dir.path}/private-$i.mp4').writeAsBytes([1]);
      }
      respond = (call) async => switch (call.method) {
        'begin' => {'count': 1, 'revision': 3},
        'page' => [
          {'id': 'ms:42:2', 'name': 'Gallery.mp4'},
        ],
        'describe' => {'duration': 1700},
        _ => null,
      };
      final batches = StreamIterator(library.scan(LibraryAccess.full));
      expect(await batches.moveNext(), isTrue);
      expect(batches.current.items.single.name, 'Gallery.mp4');
      expect(batches.current.total, 16);
      expect(calls.map((c) => c.method), ['begin', 'page']);
      expect(await batches.moveNext(), isTrue);
      expect(batches.current.items, hasLength(12));
      expect(batches.current.items.last.durationMs, 1700);
      expect(await batches.moveNext(), isTrue);
      expect(batches.current.items, hasLength(3));
      expect(await batches.moveNext(), isFalse);
    },
  );

  test(
    'A gallery scan error still exposes private videos and signals retry',
    () async {
      final dir = await Directory('${root.path}/Movies').create();
      await File('${dir.path}/private.mp4').writeAsBytes([1]);
      respond = (call) async {
        if (call.method == 'begin') throw PlatformException(code: 'access');
        return {'duration': 2200};
      };
      await expectLater(
        library.scan(LibraryAccess.full),
        emitsInOrder([
          isA<LibraryBatch>().having(
            (b) => b.items.single.durationMs,
            'duration',
            2200,
          ),
          emitsError(isA<PlatformException>()),
          emitsDone,
        ]),
      );
    },
  );

  test(
    'One hung metadata reader cannot block all imports or poison the cache',
    () async {
      final dir = await Directory('${root.path}/Movies').create();
      for (var i = 0; i < 3; i++) {
        await File('${dir.path}/private-$i.mp4').writeAsBytes([1]);
      }
      final stuck = Completer<Object?>();
      respond = (call) async => stuck.future;
      final rows = (await library.scan(LibraryAccess.denied).single).items;
      expect(rows, hasLength(3));
      expect(calls.length, 1);
      respond = (call) async => switch (call.method) {
        'begin' => {'count': 1, 'revision': 8},
        'page' => [
          {'id': 'ms:73:2', 'name': 'Gallery.mp4'},
        ],
        _ => stuck.future,
      };
      final refreshed = await library
          .scan(LibraryAccess.full)
          .toList()
          .timeout(const Duration(seconds: 2));
      expect(refreshed.first.items.single.name, 'Gallery.mp4');
      expect(refreshed.last.items, hasLength(3));
      expect(calls.map((c) => c.method), ['describe', 'begin', 'page']);
      stuck.complete({'duration': 100});
      respond = (call) async => {'duration': 2200};
      final retry = (await library.scan(LibraryAccess.denied).single).items;
      expect(retry.every((row) => row.durationMs == 2200), isTrue);
      expect(calls.where((c) => c.method == 'describe').length, 4);
    },
  );

  test('Malformed numeric metadata leaves a playable library row', () async {
    respond = (call) async => switch (call.method) {
      'begin' => {'count': 1, 'revision': 1},
      'page' => [
        {
          'id': 'ms:73:2',
          'name': 'Unknown.mkv',
          'width': double.infinity,
          'height': double.nan,
          'duration': 'unknown',
          'modified': -1,
        },
      ],
      _ => null,
    };
    final video = (await library.scan(LibraryAccess.full).single).items.single;
    expect(video.name, 'Unknown.mkv');
    expect(
      [video.width, video.height, video.durationMs, video.modifiedMs],
      [0, 0, 0, 0],
    );
  });

  test(
    'Private imports survive denial, duplicate names, cancellation and a damaged input',
    () async {
      final source = File('${root.path}/source.mp4');
      await source.writeAsBytes([1, 2, 3, 4]);
      expect(await library.importVideos(), 0);
      choices = [XFile(source.path), XFile(source.path)];
      expect(await library.importVideos(), 2);
      respond = (call) async => throw PlatformException(code: 'metadata');
      final contents = (await library.scan(LibraryAccess.blocked).single).items;
      expect(
        contents.map((v) => v.name),
        unorderedEquals(['source.mp4', 'source (2).mp4']),
      );
      expect(
        contents.every((v) => v.imported && v.durationMs == 0 && v.bytes == 4),
        isTrue,
      );
      expect(calls.map((c) => c.method), ['describe', 'describe']);
      await library.scan(LibraryAccess.denied).drain<void>();
      expect(calls.length, 2, reason: 'unchanged files reuse metadata');
      final target = await library.resolve(contents.first);
      expect(target, isNot(source.path));
      await library.removeImport(contents.first);
      expect(await File(target!).exists(), isFalse);
      expect(await source.readAsBytes(), [1, 2, 3, 4]);
      final second = contents.last;
      await File(second.path!).writeAsBytes([2, 4]);
      await expectLater(
        library.removeImport(second),
        throwsA(MediaProblem.unavailable),
      );
      expect(await File(second.path!).length(), 2);
      const invalid = LocalVideo(
        id: 'doc:source.mp4',
        name: 'source.mp4',
        addedMs: 0,
        durationMs: 0,
        path: '/source.mp4',
      );
      await expectLater(
        library.removeImport(invalid),
        throwsA(MediaProblem.permission),
      );
      await expectLater(
        library.removeImport(movie),
        throwsA(MediaProblem.permission),
      );
      expect(await source.readAsBytes(), [1, 2, 3, 4]);
    },
  );

  test(
    'A short read cannot publish a partial video or clobber its namesake',
    () async {
      final source = File('${root.path}/movie.mp4');
      await source.writeAsBytes([1, 2, 3, 4]);
      choices = [XFile(source.path)];
      expect(await library.importVideos(), 1);
      final folder = Directory('${root.path}/Movies');
      // The provider closed the stream normally, but only returned half the movie.
      choices = [
        XFile.fromData(
          Uint8List.fromList([5, 6]),
          path: source.path,
          length: 4,
        ),
      ];
      await expectLater(library.importVideos(), throwsA(MediaProblem.storage));
      expect((await folder.list().toList()).length, 1);
      expect(await Directory('${root.path}/cache').list().toList(), isEmpty);
      expect(await File('${folder.path}/movie.mp4').readAsBytes(), [
        1,
        2,
        3,
        4,
      ]);
      expect(await source.readAsBytes(), [1, 2, 3, 4]);
    },
  );

  test(
    'a mixed batch waits for system permission before touching imports',
    () async {
      const gallery = LocalVideo(
        id: 'ms:15:3',
        name: 'beach.mp4',
        addedMs: 3000,
        durationMs: 12000,
        modifiedMs: 7000,
        bytes: 456,
      );
      final source = File('${root.path}/picked.mp4');
      await source.writeAsBytes([3, 1, 4]);
      choices = [XFile(source.path)];
      await library.importVideos();
      final copy =
          (await library.scan(LibraryAccess.denied).single).items.single;
      var approve = false;
      final captured = <Object?>[];
      respond = (call) async {
        captured.add(call.arguments);
        return {
          'cancelled': !approve,
          'removed': approve ? [gallery.id, 'ms:1:2'] : <String>[],
        };
      };
      final cancel = await library.deleteVideos([copy, gallery]);
      expect(cancel.cancelled, isTrue);
      expect(cancel.removed, isEmpty);
      expect(await File(copy.path!).exists(), isTrue);
      expect(captured.single, {
        'items': [
          {
            'id': gallery.id,
            'modified': 7000,
            'bytes': 456,
            'name': gallery.name,
          },
        ],
      });
      expect(calls.last.method, 'deleteVideos');
      approve = true;
      final success = await library.deleteVideos([gallery, copy]);
      expect(success.removed, {gallery.id, copy.id});
      expect(success.cancelled, isFalse);
      expect(await File(copy.path!).exists(), isFalse);
      expect(await source.readAsBytes(), [3, 1, 4]);
    },
  );

  test('bulk deletion limits the request size and stops on denial', () async {
    final gallery = List.generate(
      4001,
      (i) => LocalVideo(
        id: 'ms:${i + 1}:42',
        name: 'movie$i.mp4',
        addedMs: 42000,
        durationMs: 500,
      ),
    );
    final sizes = <int>[];
    respond = (call) async {
      final rows = call.arguments['items'] as List;
      sizes.add(rows.length);
      if (sizes.length == 1) {
        return {
          'removed': [for (final row in rows) row['id']],
          'cancelled': false,
        };
      }
      return {'removed': <String>[], 'cancelled': true};
    };
    final result = await library.deleteVideos(gallery);
    expect(result.cancelled, isTrue);
    expect(sizes, [2000, 2000]);
    expect(result.removed, gallery.take(2000).map((v) => v.id).toSet());
  });

  test(
    'deleting selected imports protects changed files, symlinks and originals',
    () async {
      final source = File('${root.path}/clip.mp4');
      await source.writeAsBytes([1, 2, 3]);
      choices = List.filled(3, XFile(source.path));
      await library.importVideos();
      final copies = (await library.scan(LibraryAccess.denied).single).items;
      final changed = File(copies[0].path!);
      await changed.writeAsBytes([4, 5]);
      final replaced = File(copies[2].path!);
      await replaced.delete();
      await Link(replaced.path).create(source.path);
      final result = await library.deleteVideos(copies);
      expect(result.removed, {copies[1].id});
      expect(await changed.length(), 2);
      expect(await source.readAsBytes(), [1, 2, 3]);
      expect(await Link(replaced.path).exists(), isTrue);
      expect(calls.where((c) => c.method == 'deleteVideos'), isEmpty);
    },
  );

  test('an incoming read grant cannot be used to delete media', () async {
    const grant = LocalVideo(
      id: 'view:abc',
      name: 'movie.mp4',
      addedMs: 0,
      durationMs: 100,
    );
    await expectLater(
      library.deleteVideos([grant]),
      throwsA(MediaProblem.permission),
    );
    expect(calls, isEmpty);
  });

  test(
    'An empty import never replaces an existing movie or leaves partial files',
    () async {
      final empty = File('${root.path}/broken.avi');
      await empty.create();
      choices = [XFile(empty.path)];
      await expectLater(library.importVideos(), throwsA(MediaProblem.storage));
      expect(await Directory('${root.path}/Movies').list().toList(), isEmpty);
      expect(await empty.exists(), isTrue);
    },
  );

  test(
    'Thumbnails deduplicate work, allow only two requests and discard stale completions',
    () async {
      final replies = <Completer<Object?>>[];
      respond = (call) async {
        final response = Completer<Object?>();
        replies.add(response);
        return response.future;
      };
      final first = library.thumbnail(movie);
      final identicalRequest = library.thumbnail(movie);
      final second = library.thumbnail(other);
      final waiting = library.thumbnail(silent);
      expect(identical(first, identicalRequest), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(replies.length, 2);
      library.clearThumbnails();
      expect(await waiting, isNull);
      for (final reply in replies) {
        reply.complete(Uint8List.fromList([1, 2]));
      }
      expect(await first, isNull);
      expect(await second, isNull);
      respond = (call) async => Uint8List.fromList([3]);
      expect(await library.thumbnail(movie), [3]);
      expect(await library.thumbnail(movie), [3]);
      expect(calls.length, 3);
      await library.thumbnail(movie, large: true);
      expect((calls.last.arguments as Map)['edge'], 960);
    },
  );

  test(
    'Player covers never start thumbnail work or reuse a modified clip',
    () async {
      expect(library.cachedThumbnail(movie), isNull);
      expect(calls, isEmpty);
      respond = (call) async => Uint8List.fromList([calls.length]);
      final small = await library.thumbnail(movie);
      expect(identical(library.cachedThumbnail(movie), small), isTrue);
      expect(library.cachedThumbnail(other), isNull);
      final large = await library.thumbnail(movie, large: true);
      expect(identical(library.cachedThumbnail(movie), large), isTrue);
      const revised = LocalVideo(
        id: 'id:a',
        name: 'Another.sunset.mp4',
        addedMs: 100,
        durationMs: 45000,
        modifiedMs: 999,
      );
      expect(library.cachedThumbnail(revised), isNull);
      library.clearThumbnails();
      expect(library.cachedThumbnail(movie), isNull);
      expect(calls.map((call) => call.method), ['thumbnail', 'thumbnail']);
    },
  );

  test(
    'Cloud downloads require explicit playback and only session paths are released',
    () async {
      respond = (call) async {
        if (call.method == 'resolve') {
          final args = call.arguments as Map;
          if (args['download'] == true) return '/tmp/luma-session/test.mov';
          throw PlatformException(code: 'cloud');
        }
        return null;
      };
      expect(await library.resolve(movie, probe: true), isNull);
      await expectLater(library.resolve(movie), throwsA(MediaProblem.cloud));
      final path = await library.resolve(movie, download: true);
      await library.release('/gallery/clip.mov');
      await library.release(path!);
      expect(calls.where((c) => c.method == 'release').length, 1);
      expect((calls.last.arguments as Map)['path'], path);
    },
  );

  testWidgets(
    'A timeout from a superseded request never cancels a newer selection',
    (tester) async {
      final pending = Completer<Object?>();
      respond = (call) async {
        if (call.method == 'resolve') {
          return (call.arguments as Map)['id'] == movie.id
              ? pending.future
              : '/other.mp4';
        }
        return null;
      };
      final old = library.resolve(movie);
      await tester.pump(const Duration(seconds: 5));
      await library.cancel();
      expect(await library.resolve(other), '/other.mp4');
      await tester.pump(const Duration(seconds: 42));
      expect(await old, isNull);
      expect(calls.where((c) => c.method == 'cancel').length, 1);
      pending.complete(null);
    },
  );
}
