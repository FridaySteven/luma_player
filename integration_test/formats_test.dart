import 'dart:convert';
import 'dart:io';

import 'package:feed_video_compat/feed_video_compat.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/app/di/service_locator.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const session = String.fromEnvironment('LUMA_LAB');
  const size = int.fromEnvironment('LUMA_LAB_SIZE');
  const noEncode = bool.fromEnvironment('LUMA_LAB_DISABLE_ENCODE');
  if (session.isEmpty) return;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'Imported local file playback and safe rejection matrix',
    (t) async {
      expect(session, matches(RegExp(r'^luma-lab-[0-9a-f]{32}$')));
      final root = await getApplicationDocumentsDirectory();
      final stage = Directory(path.join(root.path, session));
      final folder = await Directory(
        path.join(root.path, 'Movies'),
      ).create(recursive: true);
      final files = await stage
          .list(followLinks: false)
          .where((f) => f is File)
          .cast<File>()
          .toList();
      expect(files, hasLength(size));
      final copies = <File>[];
      final prefix = '$session-';
      addTearDown(() async {
        for (final copy in copies) {
          if (await copy.exists()) await copy.delete();
          if (getIt.isRegistered<ViewingHistory>()) {
            await getIt<ViewingHistory>().forget(
              'doc:${path.basename(copy.path)}',
            );
          }
        }
      });
      for (final source in files) {
        final name = path.basename(source.path);
        expect(name, matches(RegExp(r'^bench-[a-zA-Z0-9._-]+$')));
        final dest = path.join(folder.path, '$prefix$name');
        expect(
          await FileSystemEntity.type(dest, followLinks: false),
          FileSystemEntityType.notFound,
        );
        copies.add(await source.rename(dest));
      }
      await stage.delete();

      final j = Journey(t);
      await j.launch();
      final prefs = getIt<PlaybackPreferences>();
      final previous = prefs.allowSoftwareVideo;
      final muted = prefs.muted;
      final repeat = prefs.repeat;
      addTearDown(() async {
        await prefs.setSoftwareVideo(previous);
        await prefs.setMuted(muted);
        await prefs.setRepeat(repeat);
      });
      await prefs.setSoftwareVideo(!noEncode);
      await prefs.setMuted(false);
      await prefs.setRepeat(QueueRepeat.off);
      await j.sorted();
      await j.tip('Search videos');
      await t.enterText(find.byType(TextField), prefix);
      await j.until(
        () => j.state.query == prefix && j.state.visible.length == size,
        'filter the lab input set',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await j.wait(480);
      await j.tap(j.tile(j.state.visible.first), ms: 30);
      await j.until(() => j.onPlayer, 'player route');
      final p = j.player;
      expect(p.count, size);
      final adapter = p.feed.compatibility! as LocalVideoCompatibility;
      final clock = Stopwatch()..start();
      final records = <String, Map<String, Object?>>{};
      final playedCopies = <String>{};
      final starts = <String, int>{};
      final peaks = <String, int>{};
      final moving = <String>{};
      final buffering = <String>{};
      final stalls = <String, int>{};

      // Capture the terminal callback synchronously. On its next microtask the
      // real player advances the queue, replacing the completed playback state.
      void observe() {
        final video = p.video;
        final frame = p.frame;
        final id = video.id;
        if (p.opening ||
            records.containsKey(id) ||
            (frame.id != id && !p.failed)) {
          return;
        }
        final now = clock.elapsedMilliseconds;
        if (frame.playerCount > (peaks[id] ?? 0)) peaks[id] = frame.playerCount;
        if (frame.hasFrame) starts.putIfAbsent(id, () => now);
        if (frame.isPlaying &&
            frame.hasFrame &&
            frame.position > Duration.zero) {
          moving.add(id);
        }
        if (frame.phase != FeedPhase.buffering) {
          buffering.remove(id);
        } else if (moving.contains(id) && buffering.add(id)) {
          stalls[id] = (stalls[id] ?? 0) + 1;
        }
        if (!p.failed && !p.ended) return;
        final source = Uri.file(video.path!);
        final copy = adapter.peek(source);
        // A subsequent preparation can evict this copy before the next
        // test pump. Validate its ownership while this clip is still active.
        if (frame.usedAlternative &&
            copy != null &&
            copy != source &&
            File.fromUri(copy).existsSync()) {
          playedCopies.add(id);
        }
        final streaming = p.feed.isStreamingMovie;
        if (streaming) {
          expect(copy, isNull);
          final index = adapter.activeMovie;
          if (index != null) expect(index.bytesServed, greaterThan(0));
          if (p.feed.isStreamingSoftware || p.feed.isStreamingAudio) {
            expect(adapter.softwareWindows, greaterThan(0));
          }
          playedCopies.add(id);
        }
        final mode = p.failed
            ? 'rejected'
            : !frame.usedAlternative
            ? 'original'
            : streaming && !p.feed.isStreamingSoftware ||
                  copy != null && adapter.isRemuxed(copy)
            ? 'remux'
            : 'encode';
        final row = <String, Object?>{
          'file': video.name.substring(prefix.length),
          'outcome': mode,
          'onDemand': streaming,
          'failure': frame.failure?.name ?? p.problem?.name ?? '',
          'outputWidth': frame.width,
          'outputHeight': frame.height,
          'frames': frame.renderedFrames,
          'drops': frame.droppedFrames,
          'firstFrameMs': frame.firstFrame?.inMilliseconds,
          'elapsedMs': now - (starts[id] ?? now),
          'durationMs': frame.duration.inMilliseconds,
          'stalls': stalls[id] ?? 0,
          'audioSelected': frame.audioSelected,
          'attempts': frame.attempts,
          'slots': peaks[id] ?? 0,
          'decoder': frame.decoder ?? '',
        };
        records[id] = row;
        debugPrintSynchronously('LUMA_FORMAT ${jsonEncode(row)}');
      }

      p.addListener(observe);
      observe();
      var originals = 0;
      for (var i = 0; i < size; i++) {
        final item = p.queue.items[i];
        final watchdog = Stopwatch()..start();
        while (!records.containsKey(item.id)) {
          if (watchdog.elapsed.inSeconds >= 68) {
            fail(
              'No terminal state for ${item.name}. '
              'Current ${p.video.name} ${p.frame.phase} at ${p.positionMs} ms',
            );
          }
          await t.pump(const Duration(milliseconds: 15));
        }
        final row = records[item.id]!;
        expect(p.feed.videos.length, lessThanOrEqualTo(3));
        expect(row['slots'], lessThanOrEqualTo(1));
        if (noEncode) expect(row['outcome'], isNot('encode'));
        if (row['outcome'] == 'rejected') {
          expect(p.frame.isPlaying, isFalse);
          await j.until(
            () => find.text('Can’t play this video').evaluate().isNotEmpty,
            'visible rejection',
          );
          if (i + 1 < size) await j.control('next', ms: 30);
        } else {
          expect(starts, contains(item.id));
          expect(row['frames'], greaterThanOrEqualTo(3));
          if (row['outcome'] == 'original') {
            originals++;
          } else {
            expect(playedCopies, contains(item.id));
          }
        }
      }
      p.removeListener(observe);
      expect(records, hasLength(size));
      if (size >= 10) expect(originals, greaterThan(0));
      await j.back();
      await j.tip('Cancel');
      await j.open('Island from Above');
      await j.back();
      j.step('Original playback after the complete lab queue verified');
    },
    timeout: const Timeout(Duration(minutes: 50)),
  );
}
