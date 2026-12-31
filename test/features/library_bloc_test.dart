import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/bloc/library_bloc.dart';

import '../support/fakes.dart';

void main() {
  late MemoryHistory history;
  late MemoryLibrary library;
  late LibraryBloc bloc;
  setUp(() {
    history = MemoryHistory();
    library = MemoryLibrary();
  });
  tearDown(() async {
    await bloc.close();
    await library.changed.close();
  });
  test(
    'Open with owns a single-item queue without asking for gallery access',
    () async {
      await library.changed.close();
      final incoming = ViewLibrary()
        ..selected = movie
        ..permission = LibraryAccess.initial;
      library = incoming;
      addTearDown(incoming.pending.close);
      history.records[movie.id] = point;
      bloc = LibraryBloc(incoming, history);
      final openings = <VideoQueue>[];
      final subscription = bloc.openRequests.listen(openings.add);
      addTearDown(subscription.cancel);
      await bloc.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(incoming.requests, 0);
      expect(openings.single.items, [movie]);
      expect(openings.single.history[movie.id], point);
      expect(bloc.state.items, isEmpty);
      incoming.selected = silent;
      incoming.pending.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(openings.last.items, [silent]);
      incoming.pending.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(openings, hasLength(2));
      expect(incoming.requests, 0);
    },
  );

  test('Initial request, deduplicated pages and persisted controls', () async {
    library.permission = LibraryAccess.initial;
    history.records[movie.id] = point;
    bloc = LibraryBloc(library, history);
    await bloc.refresh();
    expect(library.requests, 1);
    expect(bloc.state.items, [movie, other, silent]);
    expect(bloc.state.total, 3);
    expect(bloc.state.resume, movie);
    bloc.add(const ChooseLayout(LibraryView.grid));
    await bloc.stream.firstWhere((s) => s.view == LibraryView.grid);
    expect(history.view, LibraryView.grid);
    bloc.add(const ChangeSort(LibraryOrder.duration));
    await bloc.stream.firstWhere((s) => s.order == LibraryOrder.duration);
    expect(history.order, LibraryOrder.duration);
    bloc.add(const SearchVideos('mkV'));
    expect((await bloc.stream.firstWhere((s) => s.query == 'mkV')).visible, [
      silent,
    ]);
  });

  test(
    'Concurrent refreshes share one scan, changes coalesce to one more',
    () async {
      final gate = library.gate = Completer();
      bloc = LibraryBloc(library, history);
      final first = bloc.refresh();
      expect(identical(first, bloc.refresh()), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(library.scans, 1);
      for (var i = 0; i < 10; i++) {
        library.changed.add(null);
      }
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await first;
      expect(library.scans, 2);
      expect(bloc.state.busy, isFalse);
    },
  );
  test(
    'Blocked permissions can open settings and do not hide private files',
    () async {
      const doc = LocalVideo(
        id: 'doc:f',
        name: 'f',
        path: '/test/f',
        addedMs: 40,
        durationMs: 100,
      );
      library.videos.add(doc);
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      expect(bloc.state.items.length, 4);
      library.permission = LibraryAccess.blocked;
      await bloc.refresh(request: true);
      expect(library.settingsOpens, 1);
      expect(library.requests, 0);
      expect(bloc.state.items, [doc]);
      expect(library.clears, greaterThan(1));
      library.permission = LibraryAccess.limited;
      library.videos = [doc, other];
      await bloc.refresh();
      expect(bloc.state.items, [doc, other]);
      expect(bloc.state.access, LibraryAccess.limited);
    },
  );
  test(
    'Denial never loops permission requests and a later grant reloads',
    () async {
      library.permission = LibraryAccess.initial;
      library.onRequest = LibraryAccess.denied;
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      expect(bloc.state.items, isEmpty);
      await bloc.refresh();
      expect(library.requests, 1);
      library.onRequest = LibraryAccess.full;
      await bloc.refresh(request: true);
      expect(library.requests, 2);
      expect(bloc.state.items.length, 3);
    },
  );
  test(
    'Recoverable scan failure and import errors never erase existing videos',
    () async {
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      library.fail = true;
      await bloc.refresh();
      expect(bloc.state.failed, isTrue);
      expect(bloc.state.items, isNotEmpty);
      library.fail = false;
      await bloc.refresh();
      expect(bloc.state.failed, isFalse);
      bloc.add(const ImportVideos());
      final notice = await bloc.stream.firstWhere(
        (s) => s.notice == LibraryNotice.importFailed,
      );
      expect(notice.noticeId, 1);
      await bloc.refresh();
      expect(bloc.state.importing, isFalse);
      expect(bloc.state.items.length, 3);
    },
  );
  test(
    'Forget position keeps the clip and does not request deletion',
    () async {
      history.records[movie.id] = point;
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      bloc.add(const ForgetPosition(movie));
      await bloc.stream.firstWhere((s) => s.history.isEmpty);
      expect(bloc.state.resume, isNull);
      expect(bloc.state.items, contains(movie));
      expect(library.deletions, isEmpty);
    },
  );

  test(
    'cancelled system consent leaves all history and videos in place',
    () async {
      history.records[movie.id] = point;
      final pending = Completer<DeletionResult>();
      library.onDelete = (_) => pending.future;
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      final request = DeleteVideos([movie, other]);
      bloc.add(request);
      await bloc.stream.firstWhere((s) => s.deleting);
      bloc.add(request);
      await Future<void>.delayed(Duration.zero);
      expect(library.deletions, hasLength(1));
      pending.complete((removed: <String>{}, cancelled: true));
      await bloc.stream.firstWhere((s) => !s.deleting);
      await bloc.refresh();
      expect(bloc.state.items, [movie, other, silent]);
      expect(bloc.state.history[movie.id], point);
      expect(bloc.state.noticeId, 0);
    },
  );

  test('partial success forgets only confirmed, requested videos', () async {
    history.records.addAll({
      movie.id: point,
      other.id: point,
      silent.id: point,
    });
    library.onDelete = (_) async => (removed: {other.id}, cancelled: false);
    bloc = LibraryBloc(library, history);
    await bloc.refresh();
    bloc.add(DeleteVideos([movie, other]));
    await bloc.stream.firstWhere((s) => s.notice == LibraryNotice.removeFailed);
    await bloc.refresh();
    expect(bloc.state.items, [movie, silent]);
    expect(history.records.keys, unorderedEquals([movie.id, silent.id]));
    expect(bloc.state.history, history.records);
  });

  test('declining a later prompt keeps the remaining bookmarks', () async {
    history.records.addAll({movie.id: point, other.id: point});
    library.onDelete = (_) async => (removed: {movie.id}, cancelled: true);
    bloc = LibraryBloc(library, history);
    await bloc.refresh();
    bloc.add(DeleteVideos([movie, other]));
    final notice = await bloc.stream.firstWhere((s) => s.notice != null);
    expect(notice.notice, LibraryNotice.removePartial);
    await bloc.refresh();
    expect(bloc.state.items, [other, silent]);
    expect(bloc.state.history, {other.id: point});
  });

  test(
    'a stale selection cannot delete a new version of the same video',
    () async {
      bloc = LibraryBloc(library, history);
      await bloc.refresh();
      library.videos[0] = LocalVideo(
        id: movie.id,
        name: movie.name,
        addedMs: movie.addedMs,
        durationMs: movie.durationMs,
        modifiedMs: movie.modifiedMs + 1,
      );
      await bloc.refresh();
      bloc.add(DeleteVideos([movie, other]));
      await bloc.stream.firstWhere(
        (s) => s.notice == LibraryNotice.removeFailed,
      );
      expect(library.deletions, isEmpty);
      expect(bloc.state.items, hasLength(3));
    },
  );
}
