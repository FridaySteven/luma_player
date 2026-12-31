import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/local_video.dart';

final class DeviceLibrary implements IncomingVideoSource {
  DeviceLibrary({
    this._channel = const MethodChannel('dev.nativevideo.luma/library'),
    this._documents = getApplicationDocumentsDirectory,
    this._temporary = getTemporaryDirectory,
    Future<List<XFile>> Function()? picker,
  }) : _picker = picker ?? _pick {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') _changes.add(null);
      if (call.method == 'view') _views.add(null);
    });
  }

  final MethodChannel _channel;
  final Future<Directory> Function() _documents;
  final Future<Directory> Function() _temporary;
  final Future<List<XFile>> Function() _picker;
  final _changes = StreamController<void>.broadcast();
  final _views = StreamController<void>.broadcast(sync: true);

  @override
  Stream<void> get viewRequests => _views.stream;

  @override
  Future<LocalVideo?> takeViewRequest() async {
    if (!Platform.isAndroid) return null;
    final row = await _channel
        .invokeMapMethod<String, dynamic>('view')
        .timeout(const Duration(seconds: 8));
    if (row == null) return null;
    if (row['id'] is! String ||
        !(row['id'] as String).startsWith('view:') ||
        row['name'] is! String) {
      throw MediaProblem.unavailable;
    }
    return _parse(row);
  }

  static const _largeEdge = 960;
  static const _tileEdge = 420;
  final _thumbnails = _ThumbnailCache();
  final _metadata = <String, LocalVideo>{};
  int _selection = 0;
  bool _describing = false;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<LibraryAccess> access({bool request = false}) async {
    final value = await _channel.invokeMethod<String>(
      request ? 'request' : 'access',
    );
    return LibraryAccess.values.asNameMap()[value] ?? LibraryAccess.blocked;
  }

  @override
  Future<bool> settings() async =>
      await _channel.invokeMethod<bool>('settings') ?? false;

  static int _number(Map<dynamic, dynamic> data, String key) =>
      switch (data[key]) {
        final num value when value.isFinite => value.toInt().clamp(
          0,
          0x7fffffffffffffff,
        ),
        _ => 0,
      };

  static LocalVideo _parse(Map<dynamic, dynamic> data, {String? path}) =>
      LocalVideo(
        id: data['id'] as String,
        name: data['name'] as String,
        addedMs: _number(data, 'added'),
        durationMs: _number(data, 'duration'),
        modifiedMs: _number(data, 'modified'),
        width: _number(data, 'width'),
        height: _number(data, 'height'),
        bytes: _number(data, 'bytes'),
        path: path,
      );

  @override
  Stream<LibraryBatch> scan(LibraryAccess access) async* {
    final dir = await _movies();
    final files = await dir.exists()
        ? await dir
              .list(followLinks: false)
              .where(
                (entry) =>
                    entry is File && !p.basename(entry.path).startsWith('.'),
              )
              .cast<File>()
              .toList()
        : <File>[];
    // MediaStore and Photos already know their rows. Publish them before
    // touching the contents of any private import, even a malformed one.
    var count = 0;
    Object? galleryError;
    if (access.readable) {
      try {
        final header = await _channel
            .invokeMapMethod<String, int>('begin')
            .timeout(const Duration(seconds: 15));
        count = header?['count'] ?? 0;
        const pageSize = 160;
        for (var start = 0; start < count; start += pageSize) {
          final rows = await _channel
              .invokeListMethod<Object?>('page', {
                'revision': header!['revision'],
                'start': start,
                'limit': pageSize,
              })
              .timeout(const Duration(seconds: 15));
          final items = <LocalVideo>[];
          for (final row in rows ?? const []) {
            if (row is Map && row['id'] is String && row['name'] is String) {
              items.add(_parse(row));
            }
          }
          yield LibraryBatch(items, count + files.length);
        }
      } on PlatformException catch (error) {
        galleryError = error;
      } on TimeoutException catch (error) {
        galleryError = error;
      }
    }
    if (files.isEmpty) {
      _metadata.clear();
      if (galleryError != null) throw galleryError;
      if (count == 0) yield const LibraryBatch([], 0);
      return;
    }
    yield* _imports(files, count + files.length);
    // Keep any accessible private rows visible alongside the retry action.
    if (galleryError != null) throw galleryError;
  }

  // Files imports are independent of broad gallery permission. Only this
  // app-owned folder is enumerated. No recursive device storage crawl.
  Future<Directory> _movies() async =>
      Directory(p.join((await _documents()).path, 'Movies'));

  Stream<LibraryBatch> _imports(List<File> files, int total) async* {
    var items = <LocalVideo>[];
    final seen = <String>{};
    var probe = true;
    var batchSize = 12;
    for (final entry in files) {
      final stat = await entry.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      final name = p.basename(entry.path);
      final id = 'doc:$name';
      final modified = stat.modified.millisecondsSinceEpoch;
      seen.add(id);
      final prior = _metadata[id];
      if (prior != null &&
          prior.modifiedMs == modified &&
          prior.bytes == stat.size) {
        items.add(prior);
      } else {
        Map<dynamic, dynamic>? details;
        // A timeout only stops Dart waiting. While the original native read
        // is still outstanding, even another refresh should skip this work.
        if (_describing) probe = false;
        if (probe) {
          _describing = true;
          try {
            details = await _channel
                .invokeMapMethod<String, Object?>('describe', {
                  'path': entry.path,
                })
                .whenComplete(() => _describing = false)
                .timeout(const Duration(seconds: 4));
          } on PlatformException {
            // The native player may still handle this file when opened.
          } on TimeoutException {
            // Avoid queuing another probe behind a stuck metadata reader.
            // Retry uncached entries on the next refresh.
            probe = false;
          }
        }
        final item = _parse({
          ...?details,
          'id': id,
          'name': name,
          'added': modified,
          'modified': modified,
          'bytes': stat.size,
        }, path: entry.path);
        items.add(item);
        if (probe) _metadata[id] = item;
      }
      if (items.length == batchSize) {
        yield LibraryBatch(items, total);
        batchSize = 64;
        items = [];
      }
    }
    if (items.isNotEmpty) yield LibraryBatch(items, total);
    _metadata.removeWhere((key, _) => !seen.contains(key));
  }

  static Future<List<XFile>> _pick() => openFiles(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Video',
        uniformTypeIdentifiers: [
          'public.movie',
          'public.video',
          'org.matroska.mkv',
          'org.webmproject.webm',
          'public.avi',
        ],
        mimeTypes: [
          'video/*',
          'application/x-matroska',
          'application/mp4',
          'application/mxf',
          'application/vnd.rn-realmedia',
          'application/vnd.rn-realmedia-vbr',
        ],
      ),
    ],
  );

  @override
  Future<int> importVideos() async {
    final chosen = await _picker();
    if (chosen.isEmpty) return 0;
    final folder = await (await _movies()).create(recursive: true);
    final cache = await _temporary();
    var saved = 0;
    var failed = false;
    for (final file in chosen) {
      final name = p
          .basename(file.name)
          .replaceAll(RegExp(r'[\x00-\x1f/\\]'), '_')
          .replaceFirst(RegExp(r'^\.+'), '');
      if (name.isEmpty) {
        failed = true;
        continue;
      }
      var target = File(p.join(folder.path, name));
      var suffix = 2;
      while (await target.exists()) {
        target = File(
          p.join(
            folder.path,
            '${p.basenameWithoutExtension(name)} (${suffix++})${p.extension(name)}',
          ),
        );
      }
      // Stage in the app cache so that even a process death cannot leave
      // a partial movie in Documents. A short stream can end without error.
      final staging = await cache.createTemp('luma-import-');
      try {
        final expected = await file.length();
        final pending = File(p.join(staging.path, 'copy'));
        await file.openRead().cast<List<int>>().pipe(pending.openWrite());
        if (expected <= 0 ||
            await pending.length() != expected ||
            await target.exists()) {
          failed = true;
          continue;
        }
        await pending.rename(target.path);
        saved++;
      } on FileSystemException {
        failed = true;
      } finally {
        await staging.delete(recursive: true);
      }
    }
    if (failed) throw MediaProblem.storage;
    return saved;
  }

  @override
  Future<void> removeImport(LocalVideo video) async {
    final path = video.path;
    final folder = await _movies();
    if (path == null ||
        p.dirname(path) != folder.path ||
        await FileSystemEntity.type(folder.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        p.basename(path) != video.name ||
        video.id != 'doc:${video.name}') {
      throw MediaProblem.permission;
    }
    final file = File(path);
    final info = await file.stat();
    if (info.size != video.bytes ||
        info.modified.millisecondsSinceEpoch != video.modifiedMs ||
        await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw MediaProblem.unavailable;
    }
    await file.delete();
    _metadata.remove(video.id);
    clearThumbnails();
  }

  @override
  Future<DeletionResult> deleteVideos(List<LocalVideo> videos) async {
    final ids = <String>{};
    final gallery = <LocalVideo>[];
    final imports = <LocalVideo>[];
    for (final item in videos) {
      if (!ids.add(item.id)) throw MediaProblem.unavailable;
      if (item.imported) {
        imports.add(item);
      } else if (item.id.startsWith('ms:') || item.id.startsWith('ph:')) {
        gallery.add(item);
      } else {
        // In particular, an Open with grant is never a deletion target.
        throw MediaProblem.permission;
      }
    }
    final removed = <String>{};
    // System consent must come first. Cancelling a mixed selection must
    // leave private copies alone, even after an earlier prompt succeeded.
    // MediaStore limits an Android 16 delete request to 2,000 URIs.
    const groupLimit = 2000;
    for (var start = 0; start < gallery.length; start += groupLimit) {
      final group = gallery
          .skip(start)
          .take(groupLimit)
          .toList(growable: false);
      final allowed = group.map((item) => item.id).toSet();
      try {
        final response = await _channel.invokeMapMethod<String, Object?>(
          'deleteVideos',
          {
            'items': [
              for (final item in group)
                {
                  'id': item.id,
                  'name': item.name,
                  'modified': item.modifiedMs,
                  'bytes': item.bytes,
                },
            ],
          },
        );
        final confirmed =
            (response?['removed'] as List?)?.whereType<String>().toSet() ??
            <String>{};
        removed.addAll(confirmed.intersection(allowed));
        if (removed.isNotEmpty) clearThumbnails();
        final cancelled = response?['cancelled'] == true;
        if (cancelled || !confirmed.containsAll(allowed)) {
          return (removed: removed, cancelled: cancelled);
        }
      } on Object {
        return (removed: removed, cancelled: false);
      }
    }
    for (final item in imports) {
      try {
        await removeImport(item);
        removed.add(item.id);
      } on Object {
        // A changed or lost private file cannot invalidate a prior success.
      }
    }
    return (removed: removed, cancelled: false);
  }

  @override
  Future<Uint8List?> thumbnail(LocalVideo video, {bool large = false}) {
    final edge = large ? _largeEdge : _tileEdge;
    return _thumbnails.request(
      '${video.cacheKey}:$edge',
      () => _channel
          .invokeMethod<Uint8List>('thumbnail', {
            'id': video.id,
            'edge': edge,
            if (video.path != null) 'path': video.path,
          })
          .timeout(const Duration(seconds: 8)),
    );
  }

  @override
  Uint8List? cachedThumbnail(LocalVideo video) =>
      _thumbnails.peek('${video.cacheKey}:$_largeEdge') ??
      _thumbnails.peek('${video.cacheKey}:$_tileEdge');

  @override
  void clearThumbnails() => _thumbnails.clear();

  @override
  Future<String?> resolve(
    LocalVideo video, {
    bool probe = false,
    bool download = false,
  }) async {
    // An old timeout must not cancel the active native request. Neighbor
    // probes never own the selection or trigger a cloud download.
    final ticket = probe ? _selection : ++_selection;
    if (video.path case final path?) {
      return await File(path).exists() ? path : null;
    }
    try {
      return await _channel
          .invokeMethod<String>('resolve', {
            'id': video.id,
            'probe': probe,
            if (video.id.startsWith('view:')) ...{
              'name': video.name,
              'bytes': video.bytes,
            },
            'download': !probe && download,
          })
          .timeout(
            Duration(
              seconds: probe
                  ? 5
                  : download || video.id.startsWith('view:')
                  ? 180
                  : 45,
            ),
          );
    } on PlatformException catch (error) {
      if (probe) return null;
      throw switch (error.code) {
        'access' => MediaProblem.permission,
        'cloud' => MediaProblem.cloud,
        'storage' => MediaProblem.storage,
        _ => MediaProblem.unavailable,
      };
    } on TimeoutException {
      if (!probe && ticket == _selection) await cancel();
      return null;
    }
  }

  @override
  Future<void> cancel() {
    _selection++;
    return _channel.invokeMethod<void>('cancel');
  }

  @override
  Future<void> release(String path) async {
    if (p.basename(p.dirname(path)) == 'luma-session') {
      await _channel.invokeMethod<void>('release', {'path': path});
    }
  }

  Future<void> close() async {
    _selection++;
    _channel.setMethodCallHandler(null);
    clearThumbnails();
    await _views.close();
    await _changes.close();
  }
}

typedef _Load = Future<Uint8List?> Function();
typedef _Request = ({String key, _Load load, Completer<Uint8List?> result});

/// Keep work and compressed bytes bounded independently of library size.
/// During a fast fling, prioritize the latest visible cells.
final class _ThumbnailCache {
  final _bytes = <String, Uint8List>{};
  final _active = <String, Future<Uint8List?>>{};
  final _waiting = ListQueue<_Request>();
  int _running = 0;
  int _size = 0;
  int _generation = 0;

  Uint8List? peek(String key) => _bytes[key];

  Future<Uint8List?> request(String key, _Load load) {
    final hit = _bytes.remove(key);
    if (hit != null) {
      _bytes[key] = hit;
      return Future.value(hit);
    }
    final inFlight = _active[key];
    if (inFlight != null) return inFlight;
    if (_waiting.length >= 64) {
      final old = _waiting.removeFirst();
      _active.remove(old.key);
      old.result.complete(null);
    }
    final result = Completer<Uint8List?>();
    _active[key] = result.future;
    _waiting.add((key: key, load: load, result: result));
    _pump();
    return result.future;
  }

  void _pump() {
    while (_running < 2 && _waiting.isNotEmpty) {
      _running++;
      unawaited(_run(_waiting.removeLast(), _generation));
    }
  }

  Future<void> _run(_Request task, int generation) async {
    Uint8List? data;
    try {
      data = await task.load();
      if (generation == _generation && data != null && data.isNotEmpty) {
        _bytes[task.key] = data;
        _size += data.length;
        while (_size > 8 * 1024 * 1024 || _bytes.length > 160) {
          _size -= _bytes.remove(_bytes.keys.first)!.length;
        }
      }
    } on Object {
      data = null;
    } finally {
      if (generation == _generation) _active.remove(task.key);
      task.result.complete(generation == _generation ? data : null);
      _running--;
      _pump();
    }
  }

  void clear() {
    _generation++;
    for (final job in _waiting) {
      job.result.complete(null);
    }
    _waiting.clear();
    _bytes.clear();
    _active.clear();
    _size = 0;
  }
}
