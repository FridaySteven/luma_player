import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:luma_player/features/player/presentation/player_session.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryLibrary library;
  late MemoryHistory history;
  late TestFeed feed;
  late PlayerSession p;
  setUp(() {
    library = MemoryLibrary();
    history = MemoryHistory();
    feed = TestFeed();
    p = session(library: library, history: history, feed: feed);
  });
  tearDown(() async {
    if (p.active) p.dispose();
    await library.changed.close();
  });
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test(
    'an incoming file releases the old player before metadata returns',
    () async {
      final views = ViewLibrary();
      final old = TestFeed();
      final current = session(library: views, history: history, feed: old);
      try {
        await current.start();
        old.report(16400);
        views.pending.add(null);
        await flush();
        expect(current.stopped, isTrue);
        expect(history.records[movie.id]?.positionMs, 16400);
        expect(old.stops, 1);
        views.pending.add(null);
        await flush();
        expect(old.stops, 1);
      } finally {
        current.dispose();
        expect(views.pending.hasListener, isFalse);
        await views.pending.close();
        await views.changed.close();
      }
    },
  );

  test(
    'Late completions and native frames from a previous selection cannot take over',
    () async {
      final old = library.requestsInFlight[movie.id] = Completer();
      final pending = p.start();
      await flush();
      expect(library.cancellations, 0);
      await p.open(1);
      expect(library.cancellations, 1);
      feed.report(4600);
      old.complete('/tmp/luma-session/old.mov');
      await pending;
      expect(library.released, contains('/tmp/luma-session/old.mov'));
      feed.report(39000, id: movie.id);
      expect(p.positionMs, 4600);
      expect(feed.requests, [other.id]);
      expect(history.records.keys, [other.id]);
      expect(p.video, other);
    },
  );

  test('a slow next item immediately revokes a pending first frame', () async {
    await p.start();
    feed.report(0, withFrame: false, phase: FeedPhase.buffering);
    final gate = library.requestsInFlight[other.id] = Completer();
    final pending = p.open(1);
    await flush();
    expect(feed.stops, 1);
    expect(feed.requests, [movie.id]);
    expect(p.opening, isTrue);
    gate.complete('/media/second.mp4');
    await pending;
    expect(feed.requests, [movie.id, other.id]);
    expect(p.opening, isFalse);
  });

  test(
    'Stopping while resolving releases a late resource and replay starts cleanly',
    () async {
      final gate = library.requestsInFlight[movie.id] = Completer();
      final running = p.start();
      await flush();
      p.stop();
      gate.complete('/tmp/luma-session/pending.mov');
      await running;
      expect(p.stopped, isTrue);
      expect(feed.requests, isEmpty);
      expect(library.released, ['/tmp/luma-session/pending.mov']);
      library.requestsInFlight.clear();
      p.playPause();
      await flush();
      expect(feed.requests, [movie.id]);
      expect(p.stopped, isFalse);
      expect(p.intended, isTrue);
    },
  );

  test(
    'Pause while loading controls autoplay and no frame creates no history',
    () async {
      final load = library.requestsInFlight[movie.id] = Completer();
      final selecting = p.start();
      await flush();
      p.playPause();
      expect(p.intended, isFalse);
      load.complete('/video/test.mov');
      await selecting;
      feed.report(0, withFrame: false);
      expect(p.intended, isFalse);
      p.save();
      expect(history.records, isEmpty);
      feed.report(1200);
      expect(p.ready, isTrue);
      expect(history.records[movie.id]!.positionMs, 1200);
    },
  );

  test(
    'Only current, next and previous are submitted even for a huge queue',
    () async {
      p.dispose();
      library.videos = List.generate(
        12000,
        (i) => LocalVideo(
          id: 'v$i',
          name: 'clip-$i.mp4',
          addedMs: i,
          durationMs: 50000,
        ),
      );
      feed = TestFeed();
      p = session(library: library, feed: feed, history: history, index: 9000);
      await p.start();
      expect(library.probed, isEmpty);
      feed.report(440);
      await flush();
      expect(library.probed, ['v9001', 'v8999']);
      expect(feed.videos.map((v) => v.id), ['v8999', 'v9000', 'v9001']);
      for (final target in [9001, 9015, 120, 11999, 0, 46, 44, 45]) {
        await p.open(target);
        feed.report(2100);
        await flush();
        expect(
          feed.videos.every(
            (v) => (int.parse(v.id.substring(1)) - target).abs() <= 1,
          ),
          isTrue,
        );
      }
      expect(feed.maxWindow, 3);
    },
  );

  test(
    'Pause during a deep resume opens muted at the saved scene in one request',
    () async {
      p.dispose();
      history.records[movie.id] = point;
      final prefs = MemoryPlaybackPreferences()
        ..repeat = QueueRepeat.single
        ..muted = true;
      feed = TestFeed();
      p = session(
        library: library,
        history: history,
        feed: feed,
        preferences: prefs,
      );
      final gate = library.requestsInFlight[movie.id] = Completer();
      final loading = p.start();
      await flush();
      p.pause();
      gate.complete('/video/resume.mp4');
      await loading;
      expect(feed.playing, isFalse);
      expect(feed.muted, isTrue);
      expect(feed.loop, isTrue);
      expect(feed.starts.single, const Duration(milliseconds: 5600));
      expect(feed.seeks, isEmpty);
      feed.report(0, withFrame: false);
      expect(p.positionMs, 5600);
      expect(history.saves, 0);
      feed.report(5600);
      expect(p.intended, isFalse);
      expect(history.records[movie.id]!.positionMs, 5600);
      await p.open(1);
      expect(feed.starts.last, isNull);
      expect(feed.muted, isTrue);
      expect(feed.loop, isTrue);
    },
  );

  test(
    'a closing route cannot overwrite the bookmark read by the library',
    () async {
      await p.start();
      feed.report(2100);
      feed.report(6509);
      p.leave();
      expect(p.active, isFalse);
      final onBack = history.records[movie.id];
      expect(onBack?.positionMs, 6509);
      feed.report(6753);
      p.didChangeAppLifecycleState(AppLifecycleState.inactive);
      p.dispose();
      expect(history.records[movie.id], same(onBack));
    },
  );

  test('Seeking stores user intent until native playback catches up', () async {
    await p.start();
    feed.report(3200);
    p.seek(24000);
    feed.report(3300);
    expect(p.positionMs, 24000);
    expect(history.records[movie.id]!.positionMs, 24000);
    feed.report(24100);
    p.pause();
    expect(history.records[movie.id]!.positionMs, 24100);
    p.stop();
    expect(p.positionMs, 0);
    expect(history.records[movie.id]!.positionMs, 24100);
    await p.open(0);
    expect(feed.starts.last, const Duration(milliseconds: 24100));
    expect(feed.seeks, [24000]);
    expect(p.intended, isTrue);
    expect(p.resumedAt, 24100);
    await p.open(0, fromStart: true);
    expect(p.resumedAt, 0);
    expect(feed.starts.last, isNull);
  });

  for (final seekable in [true, false]) {
    test(
      'a failed resume preserves progress on early exit (seekable $seekable)',
      () async {
        await p.start();
        feed.report(15000);
        await p.open(0);
        expect(feed.starts.last, const Duration(seconds: 15));
        feed.report(0, seekable: seekable);
        expect(p.canSeek, seekable);
        expect(p.canMark, seekable);
        expect(p.resumedAt, 0);
        expect(p.missedResume, 15000);
        feed.report(1500, seekable: seekable);
        p.pause();
        expect(history.records[movie.id]?.positionMs, 15000);
        await p.open(0);
        expect(feed.starts.last, const Duration(seconds: 15));
        feed.report(15043);
        expect(p.resumedAt, 15000);
        expect(p.missedResume, 0);
        expect(history.records[movie.id]?.positionMs, 15043);
      },
    );
  }

  test('a deliberate restart or seek replaces a missed bookmark', () async {
    await p.start();
    feed.report(12000);
    await p.open(0);
    feed.report(1000, seekable: false);
    p.seek(34000);
    expect(feed.seeks, isEmpty);
    expect(await p.markPoint(SectionPoint.a), MarkOutcome.cancelled);
    feed.report(13000, seekable: false);
    p.pause();
    expect(history.records[movie.id]?.positionMs, 13000);
    await p.open(0);
    feed.report(0);
    p.seek(2500);
    expect(history.records[movie.id]?.positionMs, 2500);
    await p.open(0, fromStart: true);
    feed.report(1000);
    expect(history.records[movie.id]?.positionMs, 1000);
  });

  test(
    'speed lock restores the prior preset and paused intent on unlock',
    () async {
      await p.start();
      feed.report(5000);
      feed.setSpeed(1.5);
      p.pause();
      p.beginHold();
      expect(feed.speed, 2);
      p.changeHoldSpeed(.1);
      p.toggleSpeedLock();
      p.endHold();
      expect(feed.speed, .1);
      expect(p.speedLocked, isTrue);
      expect(p.holding, isFalse);
      expect(p.intended, isTrue);
      p.beginHold();
      expect(feed.speed, .1);
      p.changeHoldSpeed(4);
      expect(feed.speed, 4);
      p.toggleSpeedLock();
      p.endHold();
      expect(p.intended, isFalse);
      expect(p.speedLocked, isFalse);
      expect(feed.speed, 1.5);
    },
  );

  test(
    'a speed lock cannot leak through pause, focus, end or queue changes',
    () async {
      await p.start();
      feed.report(4000);
      void lock() {
        p.beginHold();
        p.changeHoldSpeed(4);
        p.toggleSpeedLock();
        p.endHold();
        expect(p.speedLocked, isTrue);
      }

      lock();
      p.pause();
      expect(p.speedLocked, isFalse);
      lock();
      // The native controller may see the focus change first.
      feed.endFastForward();
      p.didChangeAppLifecycleState(AppLifecycleState.inactive);
      expect(p.speedLocked, isFalse);
      expect(p.intended, isFalse);
      p.didChangeAppLifecycleState(AppLifecycleState.resumed);
      p.playPause();
      lock();
      await p.open(1);
      feed.report(4000);
      expect(p.speedLocked, isFalse);
      expect(feed.speed, 1);
      lock();
      feed.report(32000, length: 32000, phase: FeedPhase.ended);
      expect(p.speedLocked, isFalse);
      await flush();
      expect(p.index, 2);
      expect(feed.speed, 1);
    },
  );

  test(
    'Identical checkpoints are coalesced but reopening counts as a new view',
    () async {
      await p.start();
      feed.report(1900);
      expect(history.saves, 1);
      p.pause();
      p.didChangeAppLifecycleState(AppLifecycleState.inactive);
      p.didChangeAppLifecycleState(AppLifecycleState.resumed);
      p.save();
      expect(history.saves, 1);
      await p.open(0);
      feed.report(1900);
      expect(history.saves, 2);
      p.seek(5200);
      p.pause();
      p.dispose();
      expect(history.saves, 3);
      expect(history.records[movie.id]!.positionMs, 5200);
    },
  );

  test(
    'A pause or a rewind in the end callback cancels automatic Next',
    () async {
      await p.start();
      feed.report(45000, phase: FeedPhase.ended);
      p.pause();
      await flush();
      expect(p.index, 0);
      expect(p.intended, isFalse);
      p.replay();
      feed.report(0);
      feed.report(45000, phase: FeedPhase.ended);
      p.seek(12000);
      await flush();
      expect(p.index, 0);
      expect(p.positionMs, 12000);
      expect(history.records[movie.id]!.completed, isFalse);
    },
  );

  test('A cloud-only neighbor never downloads until explicit retry', () async {
    library.errors[other.id] = MediaProblem.cloud;
    await p.start();
    feed.report(100);
    await flush();
    expect(p.ready, isTrue);
    await p.open(1);
    expect(p.problem, MediaProblem.cloud);
    expect(library.downloads, isEmpty);
    expect(history.records.containsKey(other.id), isFalse);
    p.playPause();
    await flush();
    feed.report(500);
    expect(library.downloads, [other.id]);
    expect(p.ready, isTrue);
  });

  test('Failure is contained and Next bypasses the bad entry', () async {
    await p.start();
    feed.report(0, phase: FeedPhase.failed, withFrame: false);
    expect(p.failed, isTrue);
    expect(p.intended, isFalse);
    p.skip(1);
    await flush();
    feed.report(500);
    expect(p.video, other);
    expect(p.failed, isFalse);
    expect(p.ready, isTrue);
  });

  test(
    'Natural end, one-item repeat and list wrap preserve completion',
    () async {
      await p.start();
      feed.report(41000);
      feed.report(45000, phase: FeedPhase.ended);
      await flush();
      expect(p.video, other);
      expect(history.records[movie.id]!.completed, isTrue);
      p.setRepeat(QueueRepeat.single);
      expect(feed.loop, isTrue);
      feed.report(31000, length: 32000);
      feed.report(32000, length: 32000, phase: FeedPhase.ended);
      await flush();
      expect(p.video, other);
      expect(feed.seeks.last, 0);
      p.setRepeat(QueueRepeat.all);
      await p.open(2);
      feed.report(19000, length: 19000, phase: FeedPhase.ended);
      await flush();
      expect(p.video, movie);
      expect(p.resumedAt, 0);
      expect(feed.loop, isFalse);
    },
  );

  test(
    'A queued end callback cannot advance past a later manual selection',
    () async {
      await p.start();
      feed.report(45000, phase: FeedPhase.ended);
      await p.open(2);
      await flush();
      expect(p.video, silent);
      expect(feed.requests, [movie.id, silent.id]);
    },
  );

  test(
    'Live marking samples native time once and keeps playing until B',
    () async {
      await p.start();
      feed.report(2000);
      feed.sample = () async => const Duration(milliseconds: 2207);
      final pauses = p.pauseRevision;
      p.setRepeat(QueueRepeat.all);
      expect(await p.markPoint(SectionPoint.a), MarkOutcome.pending);
      expect(p.pendingMark, (point: SectionPoint.a, ms: 2207));
      expect(p.repeat, QueueRepeat.all);
      expect(p.section, isNull);
      expect(p.intended, isTrue);
      expect(feed.seeks, isEmpty);
      feed.report(2630);
      feed.sample = () async => const Duration(milliseconds: 2706);
      expect(await p.markPoint(SectionPoint.b), MarkOutcome.invalid);
      expect(p.pendingMark?.ms, 2207);
      expect(feed.seeks, isEmpty);
      feed.sample = () async => const Duration(milliseconds: 2707);
      expect(await p.markPoint(SectionPoint.b), MarkOutcome.looping);
      expect(p.section?.length, RepeatSection.minimumMs);
      expect(p.section?.startMs, 2207);
      expect(p.repeat, QueueRepeat.off);
      expect(p.pendingMark, isNull);
      expect(p.pauseRevision, pauses);
      expect(p.intended, isTrue);
      expect(feed.seeks, [2207]);
      p.setSection(null);
      expect(p.intended, isTrue);
      expect(feed.seeks, [2207]);
    },
  );

  test(
    'While paused B can be marked first and moved before setting A',
    () async {
      await p.start();
      feed.report(4300);
      p.pause();
      feed.sample = () =>
          throw StateError('No native read required while paused');
      expect(await p.markPoint(SectionPoint.b), MarkOutcome.pending);
      p.seek(2800);
      expect(await p.markPoint(SectionPoint.b), MarkOutcome.pending);
      expect(p.pendingMark?.ms, 2800);
      p.seek(2900);
      expect(await p.markPoint(SectionPoint.a), MarkOutcome.invalid);
      expect(p.pendingMark?.ms, 2800);
      p.seek(650);
      expect(await p.markPoint(SectionPoint.a), MarkOutcome.looping);
      expect(p.section?.startMs, 650);
      expect(p.section?.endMs, 2800);
      expect(p.intended, isFalse);
      p.setSection(null);
      expect(p.intended, isFalse);
      expect(p.section, isNull);
    },
  );

  test(
    'Invalid marks at either end and short clips do not start loops',
    () async {
      await p.start();
      feed.report(499);
      expect(await p.markPoint(SectionPoint.b), MarkOutcome.invalid);
      feed.report(44501);
      expect(await p.markPoint(SectionPoint.a), MarkOutcome.invalid);
      feed.report(25, length: 499);
      expect(p.canMark, isFalse);
      expect(await p.markPoint(SectionPoint.a), MarkOutcome.cancelled);
      expect(p.pendingMark, isNull);
      expect(p.section, isNull);
      expect(feed.seeks, isEmpty);
    },
  );

  test(
    'Pending cues clear on manual edits, repeat change, failure, skip and stop',
    () async {
      await p.start();
      feed.report(500);
      await p.markPoint(SectionPoint.a);
      p.setSection(const RepeatSection(800, 2000));
      expect(p.pendingMark, isNull);
      p.setSection(null);
      feed.report(800);
      await p.markPoint(SectionPoint.a);
      p.setRepeat(QueueRepeat.single);
      expect(p.pendingMark, isNull);
      await p.markPoint(SectionPoint.b);
      expect(p.pendingMark, isNotNull);
      await p.open(1);
      expect(p.pendingMark, isNull);
      feed.report(1200);
      await p.markPoint(SectionPoint.a);
      feed.report(1200, phase: FeedPhase.failed);
      expect(p.pendingMark, isNull);
      await p.open(0);
      feed.report(2500);
      await p.markPoint(SectionPoint.b);
      p.stop();
      expect(p.pendingMark, isNull);
    },
  );

  test(
    'A late position read cannot affect a new seek, video or clear',
    () async {
      await p.start();
      for (final action in <FutureOr<void> Function()>[
        () => p.seek(2100),
        () => p.setSection(null),
        () => p.open(1),
      ]) {
        feed.report(2100);
        final reply = Completer<Duration?>();
        feed.sample = () => reply.future;
        final pending = p.markPoint(SectionPoint.a);
        await action();
        reply.complete(const Duration(seconds: 3));
        expect(await pending, MarkOutcome.cancelled);
        expect(p.pendingMark, isNull);
        expect(p.section, isNull);
      }
    },
  );

  testWidgets(
    'Missing native time falls back to the frame captured at tap time',
    (t) async {
      await p.start();
      feed.report(1760);
      final reply = Completer<Duration?>();
      feed.sample = () => reply.future;
      final pending = p.markPoint(SectionPoint.a);
      feed.report(2050);
      await t.pump(const Duration(milliseconds: 200));
      expect(await pending, MarkOutcome.pending);
      reply.complete(const Duration(seconds: 4));
      await t.pump();
      expect(p.pendingMark?.ms, 1760);
      p.dispose();
    },
  );

  testWidgets('Section repeats on the selected clock only and respects pause', (
    tester,
  ) async {
    await p.start();
    feed.report(450);
    p.setRepeat(QueueRepeat.single);
    p.setSection(const RepeatSection(500, 1100));
    expect(feed.loop, isFalse);
    expect(p.repeat, QueueRepeat.off);
    feed.report(500);
    await tester.pump(const Duration(milliseconds: 610));
    expect(feed.seeks, [500, 500]);
    feed.report(520);
    p.pause();
    await tester.pump(const Duration(seconds: 1));
    expect(feed.seeks, [500, 500]);
    p.seek(5000);
    expect(feed.seeks.last, 1099);
    p.setRepeat(QueueRepeat.all);
    expect(p.section, isNull);
    p.setSection(const RepeatSection(500, 610));
    expect(p.section, isNull);
    p.dispose();
  });

  testWidgets(
    'Timer follows manual next, cancels on Stop and never fires after dispose',
    (tester) async {
      await p.start();
      feed.report(1200);
      p.setSleep(const Duration(milliseconds: 800));
      await p.open(1);
      feed.report(2500);
      await tester.pump(const Duration(milliseconds: 840));
      expect(p.intended, isFalse);
      expect(p.deadline, isNull);
      expect(p.takeSleepNotice(), isTrue);
      expect(p.takeSleepNotice(), isFalse);
      expect(history.records[other.id]!.positionMs, 2500);
      p.setSleep(const Duration(seconds: 30));
      p.stop();
      expect(p.deadline, isNull);
      p.setSleep(const Duration(seconds: 10));
      p.dispose();
      await tester.pump(const Duration(seconds: 11));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Checkpoint survives a resource warning, a write failure only raises one notice',
    () async {
      await p.start();
      history.fail = true;
      feed.report(1300);
      await flush();
      expect(p.takeWriteNotice(), isTrue);
      expect(p.takeWriteNotice(), isFalse);
      history.fail = false;
      p.didChangeAppLifecycleState(AppLifecycleState.inactive);
      p.didHaveMemoryPressure();
      expect(p.foreground, isFalse);
      expect(library.clears, 1);
      expect(history.records[movie.id]!.positionMs, 1300);
      p.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(p.foreground, isTrue);
    },
  );
}
