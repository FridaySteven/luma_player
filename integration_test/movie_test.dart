import 'dart:convert';
import 'dart:io';

import 'package:feed_video_compat/feed_video_compat.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/app/di/service_locator.dart';
import 'package:luma_player/features/library/data/device_library.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void report(Map<String, Object?> row) =>
    debugPrint('LUMA_MOVIE ${jsonEncode(row)}');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const lab = String.fromEnvironment('LUMA_MOVIE');
  if (lab.isEmpty) return;
  const full = bool.fromEnvironment('LUMA_MOVIE_FULL');
  const interrupt = bool.fromEnvironment('LUMA_MOVIE_INTERRUPT');
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(
    'HEVC Matroska movie, sound, color and random access',
    (tester) async {
      expect(lab, matches(RegExp(r'^luma-lab-[0-9a-f]{32}$')));
      final j = Journey(tester);
      final root = await getApplicationDocumentsDirectory();
      final staged = Directory(path.join(root.path, lab));
      const name = '$lab.mkv';
      const id = 'doc:$name';
      final file = File(path.join(root.path, 'Movies', name));
      expect(
        await FileSystemEntity.type(file.path, followLinks: false),
        FileSystemEntityType.notFound,
      );
      final source = await File(
        path.join(staged.path, 'bench-movie.mkv'),
      ).rename(path.join(staged.path, name));
      addTearDown(() async {
        if (getIt.isRegistered<ViewingHistory>()) {
          await getIt<ViewingHistory>().forget(id);
        }
        if (await file.exists()) await file.delete();
        if (await source.exists()) await source.delete();
        if (await staged.exists()) await staged.delete();
      });
      // Supply only the picker result. Luma copies, scans and opens the real
      // imported file, including on iOS where MKV metadata may be absent.
      final importer = DeviceLibrary(picker: () async => [XFile(source.path)]);
      try {
        expect(await importer.importVideos(), 1);
        expect(await source.length(), 96222521);
        expect(await file.length(), 96222521);
      } finally {
        await importer.close();
      }
      await j.launch();
      final prefs = getIt<PlaybackPreferences>();
      final mute = prefs.muted;
      final repeat = prefs.repeat;
      final software = prefs.allowSoftwareVideo;
      addTearDown(() async {
        await prefs.setSoftwareVideo(software);
        await prefs.setMuted(mute);
        await prefs.setRepeat(repeat);
      });
      await prefs.setMuted(false);
      await prefs.setRepeat(QueueRepeat.off);
      // Playback after interruption must also succeed when video conversion
      // has been explicitly disabled in Luma.
      await prefs.setSoftwareVideo(!interrupt);
      final video = j.item(lab);
      expect(video.imported, isTrue);
      expect(video.id, id);
      expect(video.extension, 'MKV');
      await j.tip('Search videos');
      await tester.enterText(find.byType(TextField), lab);
      await j.until(
        () => j.state.visible.length == 1 && j.state.visible.single.id == id,
        'filter movie',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await j.wait(400);
      final timer = Stopwatch()..start();
      await j.tap(j.tile(video), ms: 30);
      await j.until(() => j.onPlayer, 'movie page');
      final p = j.player;
      final feed = p.feed;
      final stages = <String>{};
      final adapter = feed.compatibility! as LocalVideoCompatibility;
      void progress() {
        final stage = feed.preparation.value?.stage;
        if (stage == null && stages.isNotEmpty) {
          report({'inspectionEndMs': timer.elapsedMilliseconds});
        }
        if (stage != null && stages.add(stage.name)) {
          report({'preparing': stage.name, 'ms': timer.elapsedMilliseconds});
        }
      }

      feed.preparation.addListener(progress);
      progress();
      while (!p.frame.hasFrame || find.byType(Texture).evaluate().isEmpty) {
        if (p.failed ||
            timer.elapsed.inSeconds > 12 ||
            stages.any((name) => name != 'inspecting')) {
          fail('Did not open in real time: ${p.frame.failure} $stages');
        }
        await tester.pump(const Duration(milliseconds: 8));
      }
      final first = adapter.activeMovie!;
      report({
        'firstFrameMs': p.frame.firstFrame!.inMilliseconds,
        'tapToTextureMs': timer.elapsedMilliseconds,
        'served': first.bytesServed,
        'total': first.length,
        'audioPackets': first.decodedAudioPackets,
      });
      expect(first.bytesServed, inInclusiveRange(1, first.length ~/ 10));
      expect(first.decodedAudioPackets, inInclusiveRange(1, 1000));
      expect(feed.isStreamingMovie, isTrue);
      expect(adapter.cached(file.uri), isNull);
      await j.until(
        () =>
            p.failed ||
            p.canSeek && p.frame.isPlaying && p.frame.renderedFrames >= 5,
        'first five pictures',
        seconds: 12,
      );
      report({'fiveFramesMs': timer.elapsedMilliseconds});
      if (interrupt) {
        report({'interruptStream': true});
        await j.until(
          () => first.closed,
          'worker revoked on background',
          seconds: 15,
        );
        expect(await first.read(0, 1), isNull);
        await j.until(
          () =>
              p.foreground &&
              feed.isStreamingMovie &&
              p.frame.isPlaying &&
              p.frame.renderedFrames >= 5,
          'new worker after background',
          seconds: 20,
        );
        expect(adapter.activeMovie, isNot(same(first)));
        report({'revokedOnBackground': true});
      }
      feed.preparation.removeListener(progress);
      final initial = p.frame;
      report({
        'phase': initial.phase.name,
        'failure': initial.failure?.name,
        'decoder': initial.decoder,
        'audio': initial.audioSelected,
        'width': initial.width,
        'height': initial.height,
        'duration': initial.duration.inMilliseconds,
        'attempts': initial.attempts,
      });
      expect(p.failed, isFalse, reason: '${p.frame.failure} $stages');
      expect(feed.mode, FeedPlaybackMode.movie);
      expect(adapter.allowSoftwareVideo, !interrupt);
      expect(stages.difference({'inspecting'}), isEmpty);
      expect(initial.playerCount, 1);
      expect(initial.width, 1720);
      expect(initial.height, 720);
      expect(initial.usedAlternative, isTrue);
      expect(initial.duration.inMilliseconds, closeTo(734167, 1000));
      expect(initial.audioSelected, isTrue);
      expect(initial.audioUnsupported, isFalse);
      expect(feed.muted, isFalse);
      final stream = adapter.activeMovie!;
      await MovieReplayCache.reclaimAbandonedCopies();
      expect(adapter.cached(file.uri), isNull);
      expect(stream.closed, isFalse);
      final tracks = await feed.getTracks();
      report({
        'audioTracks': tracks.audio.length,
        'subtitles': tracks.subtitles.length,
      });
      expect(tracks.audio, isNotEmpty);
      expect(tracks.subtitles, hasLength(20));
      expect(feed.preparation.value, isNull);
      Future<void> capture(int target) async {
        final at = (await feed.readPosition())!.inMilliseconds;
        final ack = File(path.join(staged.path, 'capture-$at.ok'));
        report({'capture': at, 'target': target});
        await j.until(
          ack.existsSync,
          'host captured the paused frame',
          seconds: 60,
        );
        await ack.delete();
      }

      final missed = <int>[];
      // Measure demand independently of AVPlayer and Media3 clock reports.
      final atStart = stream.decodedAudioPackets;
      await j.wait(850);
      report({
        'initialReadAheadPackets': stream.decodedAudioPackets,
        'additionalPackets': stream.decodedAudioPackets - atStart,
      });
      expect(stream.decodedAudioPackets, lessThan(1500));
      Future<void> sample(int target) async {
        final elapsed = Stopwatch()..start();
        final prior = p.frame.renderedFrames;
        p.seek(target);
        await j.until(
          () =>
              p.failed ||
              p.frame.isPlaying &&
                  p.frame.renderedFrames > prior &&
                  (p.frame.position.inMilliseconds - target).abs() < 850,
          'seek to $target',
          seconds: 12,
        );
        expect(p.failed, isFalse);
        final seekMs = elapsed.elapsedMilliseconds;
        final start = p.frame;
        await j.wait(2550);
        final end = p.frame;
        final ms = (end.position - start.position).inMilliseconds;
        final frames = end.renderedFrames - start.renderedFrames;
        final drop = end.droppedFrames - start.droppedFrames;
        report({
          'seek': target,
          'seekMs': seekMs,
          'clockMs': ms,
          'frames': frames,
          'drops': drop,
          'audio': end.audioSelected,
        });
        expect(end.isPlaying, isTrue);
        expect(end.audioSelected, isTrue);
        expect(end.attempts, initial.attempts);
        expect(end.playerCount, 1);
        if (ms < 1950 ||
            ms > 3300 ||
            frames < ms * 24 * .9 / 1000 - 1 ||
            drop > 4) {
          missed.add(target);
        }
        p.pause();
        await j.until(() => !p.frame.isPlaying, 'paused');
        await j.wait(240);
        if (j.hit(j.key('more'))) await j.screenTap();
        await j.wait(300);
        await capture(target);
        feed.play();
        await j.until(
          () => p.frame.isPlaying && p.frame.audioSelected == true,
          'resume audio',
        );
      }

      for (final ms in [22000, 367000, 635000, 143000]) {
        await sample(ms);
      }
      p.pause();
      await j.until(() => !p.frame.isPlaying, 'pause for exact seek');
      // Let the paused display clock go idle. Seek in both directions
      // through the real rail. A matching media clock alone can leave the
      // previous picture on screen indefinitely when a decoder runs late.
      // Include the millisecond targets from actual taps on a 402-point
      // screen. The second pair falls between 24 fps presentation times.
      for (final target in [547500, 311500, 547548, 311713, 258000]) {
        await j.show();
        await j.wait(850);
        final before = p.frame.renderedFrames;
        final elapsed = Stopwatch()..start();
        if (target == 258000) {
          await j.seek(target);
        } else {
          final rail = tester.getRect(j.key('seek-rail'));
          await tester.tapAt(
            Offset(
              rail.left + 8 + (rail.width - 16) * target / p.durationMs,
              rail.center.dy,
            ),
          );
          await j.at(target);
        }
        await j.until(
          () =>
              p.frame.renderedFrames > before &&
              (p.frame.position.inMilliseconds - target).abs() < 500,
          'replacement picture while paused at $target',
          seconds: 8,
        );
        report({
          'pausedSeek': target,
          'pictureMs': elapsed.elapsedMilliseconds,
        });
        expect(p.intended, isFalse);
        expect(p.frame.isPlaying, isFalse);
        if (j.hit(j.key('more'))) await j.screenTap();
        // Read the actual player clock. An internal recovery step must
        // never change the requested time, even for an adjacent frame.
        final position = await feed.readPosition();
        expect(
          position?.inMilliseconds,
          closeTo(target, Platform.isIOS ? 2 : 42),
        );
        await capture(target);
      }

      final pausedPackets = stream.decodedAudioPackets;
      await j.wait(950);
      final extra = stream.decodedAudioPackets - pausedPackets;
      report({'pausedAdditionalPackets': extra});
      expect(extra, lessThan(200));
      // Hit the same HEVC boundary from the other side and immediately
      // supersede the seek. Even a late preroll must keep the final target.
      p.seek(311713);
      await j.at(311713);
      await j.wait(80);
      for (final target in [35000, 490000, 210000, 609000, 146000, 22100]) {
        p.seek(target);
        await tester.pump(const Duration(milliseconds: 28));
      }
      await j.at(22100, tolerance: 180);
      await j.wait(850);
      expect((await feed.readPosition())?.inMilliseconds, closeTo(22100, 42));
      expect(p.frame.isPlaying, isFalse);
      final english = tracks.subtitles.firstWhere(
        (t) =>
            const {'en', 'eng'}.contains(t.language?.toLowerCase()) ||
            t.label.toLowerCase().contains('english'),
      );
      expect(await feed.selectSubtitleTrack(english), isTrue);
      feed.play();
      await j.until(
        () => feed.caption.value.isNotEmpty,
        'embedded English subtitle',
        seconds: 9,
      );
      expect(p.frame.audioSelected, isTrue);
      expect(p.frame.attempts, initial.attempts);
      report({'rapidSeek': true, 'caption': true, 'captionAt': p.positionMs});
      expect(await feed.selectSubtitleTrack(null), isTrue);
      await j.until(() => feed.caption.value.isEmpty, 'disable subtitle');
      if (full) {
        p.pause();
        await j.until(() => !p.frame.isPlaying, 'paused after subtitle');
        p.seek(0);
        feed.play();
        await j.until(
          () => p.frame.isPlaying && p.frame.position.inMilliseconds < 1300,
          'restart movie',
        );
        final begin = p.frame;
        timer.reset();
        var stalls = 0;
        var lastMs = 0;
        var lastProgress = 0;
        var nextReport = 60;
        // A progressing audio clock can hide a frozen picture. Observe every
        // native state report (normally around 250 ms apart), independently
        // of the clock polling below. Exclude the seek and initial preroll.
        var frames = begin.renderedFrames;
        var lastPicture = 0;
        var longestGap = 0;
        var buffering = false;
        var rebuffers = 0;
        var soundLost = false;
        var peak = begin.playerCount;
        void observeMovie() {
          final frame = feed.value;
          if (frame.playerCount > peak) peak = frame.playerCount;
          if (frame.isPlaying && (frame.audioSelected != true || feed.muted)) {
            soundLost = true;
          }
          if (frame.phase == FeedPhase.buffering && !buffering) rebuffers++;
          buffering = frame.phase == FeedPhase.buffering;
          if (frame.renderedFrames != frames ||
              frame.phase == FeedPhase.ended) {
            final now = timer.elapsedMilliseconds;
            final gap = now - lastPicture;
            if (gap > longestGap) longestGap = gap;
            frames = frame.renderedFrames;
            lastPicture = now;
          }
        }

        feed.addListener(observeMovie);
        try {
          while (!p.ended && !p.failed && timer.elapsed.inSeconds < 800) {
            await j.wait(450);
            final now = timer.elapsedMilliseconds;
            final at = p.frame.position.inMilliseconds;
            if (at != lastMs) {
              lastProgress = now;
              lastMs = at;
            } else if (now - lastProgress > 1700 && !p.ended) {
              stalls++;
              lastProgress = now;
            }
            if (timer.elapsed.inSeconds >= nextReport) {
              report({
                'elapsed': timer.elapsed.inSeconds,
                'at': at,
                'stalls': stalls,
                'audio': p.frame.audioSelected,
                'frames': p.frame.renderedFrames - begin.renderedFrames,
                'drops': p.frame.droppedFrames - begin.droppedFrames,
              });
              expect(p.frame.audioSelected, isTrue);
              nextReport += 60;
            }
          }
        } finally {
          feed.removeListener(observeMovie);
        }
        report({
          'complete': p.ended,
          'peakPlayers': peak,
          'maxFrameReportGapMs': longestGap,
          'rebuffers': rebuffers,
          'soundLost': soundLost,
          'elapsed': timer.elapsedMilliseconds,
          'stalls': stalls,
          'frames': p.frame.renderedFrames - begin.renderedFrames,
          'drops': p.frame.droppedFrames - begin.droppedFrames,
        });
        expect(p.ended, isTrue);
        expect(p.frame.attempts, begin.attempts);
        expect(timer.elapsedMilliseconds, closeTo(734167, 12000));
        expect(
          p.frame.renderedFrames - begin.renderedFrames,
          greaterThan(17200),
        );
        expect(stalls, 0);
        expect(peak, 1);
        expect(longestGap, lessThan(1700));
        expect(rebuffers, 0);
        expect(soundLost, isFalse);
      }
      p.pause();
      await j.until(() => !p.frame.isPlaying, 'pause before leaving');
      // Only after playback, sample the same virtual byte source for the
      // host's independent full YUV and sound verification. This file never
      // enters the library, preparation pipeline, playback or replay cache.
      expect(adapter.cached(file.uri), isNull);
      expect(adapter.activeMovie, same(stream));
      report({
        'playbackBytes': stream.bytesServed,
        'audioPackets': stream.decodedAudioPackets,
      });
      final audit = File(path.join(staged.path, 'verification.mp4'));
      final ack = File(path.join(staged.path, 'verification.ok'));
      try {
        final out = await audit.open(mode: FileMode.write);
        try {
          for (var offset = 0; offset < stream.length; offset += 262144) {
            final count = (stream.length - offset).clamp(1, 262144);
            final page = await stream.read(offset, count);
            expect(page?.length, count);
            await out.writeFrom(page!);
          }
        } finally {
          await out.close();
        }
        // Compare arbitrary unaligned ranges after cache eviction. A seek
        // must reproduce the same decoded sound, including AC-3 dither.
        final straight = await audit.open();
        const points = [75, 42, 3, 86, 19, 50, 35, 42, 98];
        try {
          for (final percent in points) {
            final at = stream.length * percent ~/ 100 + 17;
            const count = 128 * 1024;
            final jumped = await stream.read(at, count);
            await straight.setPosition(at);
            expect(
              jumped,
              orderedEquals(await straight.read(count)),
              reason: 'Non-repeatable range at $at',
            );
          }
        } finally {
          await straight.close();
        }
        report({
          'auditBytes': await audit.length(),
          'matchedRanges': points.length,
        });
        await j.until(
          ack.existsSync,
          'host verification transfer',
          seconds: 75,
        );
      } finally {
        if (await audit.exists()) await audit.delete();
        if (await ack.exists()) await ack.delete();
      }
      await j.seek(143000);
      await j.back();
      await j.until(
        () => j.state.history[id]?.inProgress == true,
        'resume point',
      );
      expect(j.state.history[id]!.positionMs, closeTo(143000, 500));
      await MovieReplayCache.reclaimAbandonedCopies();
      expect(stream.closed, isTrue);
      expect(adapter.cached(file.uri), isNull);

      final reopen = Stopwatch()..start();
      await j.tap(j.tile(video), ms: 30, scroll: true);
      await j.until(
        () =>
            j.onPlayer &&
            (j.player.failed ||
                j.player.frame.isPlaying &&
                    j.player.frame.hasFrame &&
                    j.player.frame.audioSelected == true),
        'uncached movie resume',
        seconds: 8,
      );
      final next = j.player;
      expect(next.failed, isFalse);
      expect(next.resumedAt, closeTo(143000, 500));
      expect(next.frame.attempts, 2);
      expect(next.frame.usedAlternative, isTrue);
      final fresh =
          (next.feed.compatibility! as LocalVideoCompatibility).activeMovie!;
      expect(next.feed.isStreamingMovie, isTrue);
      expect(next.feed.compatibility!.cached(file.uri), isNull);
      expect(fresh, isNot(same(stream)));
      expect(next.frame.position.inMilliseconds, closeTo(143000, 1100));
      report({
        'reopenedMs': reopen.elapsedMilliseconds,
        'position': next.frame.position.inMilliseconds,
      });
      getIt<MovieReplayCache>().clear();
      expect(fresh.closed, isFalse);
      await j.back();
      getIt<MovieReplayCache>().didHaveMemoryPressure();
      expect(fresh.closed, isTrue);
      if (interrupt) {
        await j.tap(j.tile(video), ms: 30, scroll: true);
        await j.until(
          () => j.onPlayer && j.player.feed.isStreamingMovie,
          'another real-time session',
          seconds: 12,
        );
        final leaving = j.player;
        final last = (leaving.feed.compatibility! as LocalVideoCompatibility)
            .activeMovie!;
        // The new route starts with Back visible. Wait for it to accept
        // touches directly. Toggling the controls during the push can hide
        // them when the first picture and transition finish together.
        await j.tap(j.key('player-back'), ms: 60);
        expect(last.closed, isTrue);
        expect(await last.read(0, 1), isNull);
        expect(leaving.stopped, isTrue);
        expect(leaving.feed.preparation.value, isNull);
        await j.until(
          () => j.onLibrary && !j.state.busy && !j.onPlayer,
          'library after Back',
        );
        await j.tip('Cancel');
        await j.open('Island from Above');
        expect(j.player.frame.usedAlternative, isFalse);
        await j.back();
        report({'cancelOnBack': true, 'nextOriginal': true});
      }
      expect(await source.length(), 96222521);
      expect(await file.length(), 96222521);
      expect(missed, isEmpty, reason: 'Missed playback cadence after seek');
    },
    timeout: const Timeout(Duration(minutes: 21)),
  );
}
