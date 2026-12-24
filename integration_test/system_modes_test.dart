import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/features/player/data/device_levels.dart';

import 'support/journey.dart';

/// Host interaction is supplied by tool/check_system_modes.py on one named
/// virtual device. A fake lifecycle callback cannot verify background audio.
final class _Away with WidgetsBindingObserver {
  _Away(this.feed);
  final FeedPlayerController feed;
  final returned = Completer<void>();
  final hidden = Stopwatch();
  final visible = Stopwatch();
  late Duration pausedAt;
  late FeedPlayback snapshot;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !hidden.isRunning) {
      pausedAt = feed.value.position;
      hidden.start();
    } else if (state == AppLifecycleState.resumed &&
        hidden.isRunning &&
        !returned.isCompleted) {
      snapshot = feed.value;
      hidden.stop();
      visible.start();
      returned.complete();
    }
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('LUMA_VIRTUAL_OS')) return;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(
    'PiP visibility, background sound, sleep and returning to video',
    (t) async {
      final j = Journey(t);
      await j.launch();
      await j.sorted();
      await j.open('High Tide');
      final p = j.player;
      final feed = p.feed;
      await j.until(() => p.frame.audioSelected == true, 'audio track');
      const device = DeviceLevels();
      const light = DeviceLevel.brightness;
      final original = await device.read(light);
      bool brightnessChanged = false;
      Future<void> adjustBrightness() async {
        if (original == null) return;
        final from = j.point(.25, .52);
        final to = j.point(.25, original > .50 ? .68 : .36);
        await t.timedDragFrom(
          from,
          to - from,
          const Duration(milliseconds: 280),
        );
        await j.wait(170);
        final adjusted = await device.read(light);
        expect(adjusted, isNotNull);
        if (Platform.isIOS && adjusted == original) {
          expect(find.text('Brightness control unavailable'), findsOneWidget);
          j.step('Simulator brightness fixed. Verified unavailable hint.');
          return;
        }
        expect((adjusted! - original).abs(), greaterThan(.07));
        brightnessChanged = true;
      }

      final supported = await feed.isPictureInPictureSupported();
      if (supported) await adjustBrightness();
      j.step('PiP supported=$supported');
      await j.show();
      await t.tap(j.key('pip'));
      if (supported) {
        final timer = Stopwatch()..start();
        while (!feed.isInPictureInPicture && timer.elapsed.inSeconds < 10) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(feed.isInPictureInPicture, isTrue);
        final start = feed.value.position;
        debugPrintSynchronously('LUMA_OS_PIP_STARTED');
        final rendered = feed.value.renderedFrames;
        await Future<void>.delayed(const Duration(milliseconds: 5300));
        if (Platform.isAndroid) {
          expect(
            feed.value.position - start,
            greaterThan(const Duration(seconds: 2)),
          );
          expect(feed.value.renderedFrames, greaterThan(rendered));
          expect(j.onPlayer, isFalse, reason: 'No full-size chrome in PiP');
        }
        expect(feed.value.playerCount, 1);
        if (Platform.isIOS) {
          await j.tap(j.key('return-from-pip'));
        } else {
          expect(await feed.exitPictureInPicture(), isTrue);
        }
        await j.until(
          () =>
              binding.lifecycleState == AppLifecycleState.resumed &&
              !feed.isInPictureInPicture &&
              j.onPlayer &&
              p.frame.isPlaying &&
              p.frame.hasFrame &&
              p.frame.position > start,
          'PiP exit with moving video',
          seconds: 20,
        );
        expect(await device.read(light), original);
        j.step('PiP returned with advancing playback and default brightness');
      } else {
        await j.until(
          () => find
              .text('Picture in picture is unavailable here')
              .evaluate()
              .isNotEmpty,
          'PiP unavailable hint',
        );
        expect(p.frame.isPlaying, isTrue);
        expect(feed.isInPictureInPicture, isFalse);
        j.step('Unavailable PiP leaves playback active');
      }

      Future<_Away> leave(String mode) async {
        final trip = _Away(feed);
        binding.addObserver(trip);
        try {
          debugPrintSynchronously('LUMA_OS_HOME_$mode');
          await trip.returned.future.timeout(const Duration(seconds: 45));
          expect(
            trip.hidden.elapsedMilliseconds,
            greaterThan(3000),
            reason: 'The OS must actually background the player for $mode',
          );
          return trip;
        } finally {
          binding.removeObserver(trip);
        }
      }

      await j.tool('Background audio');
      await j.until(
        () => feed.backgroundAudioEnabled,
        'background audio enabled',
      );
      await adjustBrightness();
      final trip = await leave('AUDIO');
      await j.until(
        () =>
            p.frame.hasFrame &&
            p.frame.isPlaying &&
            p.frame.renderedFrames > 0 &&
            p.frame.renderedFrames != trip.snapshot.renderedFrames &&
            p.frame.position != trip.snapshot.position,
        'return from audio with new video frame',
        seconds: 20,
      );
      trip.visible.stop();
      expect(await device.read(light), original);
      if (brightnessChanged) {
        j.step('Restored brightness while the app was away');
      }
      // Flutter can receive its paused callback after the native player has
      // already switched to audio. This delta includes the OS transition.
      final audible = p.frame.position - trip.pausedAt - trip.visible.elapsed;
      j.step(
        'Media clock advanced ${audible.inMilliseconds}ms over the transition, '
        'hidden for ${trip.hidden.elapsedMilliseconds}ms',
      );
      expect(
        audible.inMilliseconds,
        greaterThan(trip.hidden.elapsedMilliseconds * .7),
      );
      expect(audible.inMilliseconds, greaterThan(3000));
      expect(feed.backgroundAudioEnabled, isTrue);
      await j.paused();
      expect(feed.backgroundAudioEnabled, isFalse);
      await j.control('bottom-play');
      await j.playing('High Tide');
      await j.control('mute');
      await j.tool('Background audio');
      expect(feed.backgroundAudioEnabled, isFalse);
      await j.control('mute');
      await j.tool('Background audio');
      await j.until(
        () => feed.backgroundAudioEnabled,
        'background audio restored after unmute',
      );
      final beforeTimer = p.frame.position;
      p.setSleep(const Duration(milliseconds: 2500));
      final sleeping = await leave('TIMER');
      await j.until(
        () => p.deadline == null && !p.intended && !feed.backgroundAudioEnabled,
        'timer turns off playback and audio',
      );
      await j.wait(600);
      final played = p.positionMs - sleeping.pausedAt.inMilliseconds;
      j.step(
        'Sleep test advanced ${played}ms across ${sleeping.hidden.elapsedMilliseconds}ms hidden',
      );
      expect(p.frame.isPlaying, isFalse);
      await j.control('bottom-play');
      await j.playing('High Tide');
      // Check the resumed native frame too. A stale paused snapshot alone
      // could miss playback that continued behind the backgrounded app.
      final timerDelta = p.frame.position - beforeTimer;
      j.step(
        'After sleep the next native frame is ${timerDelta.inMilliseconds}ms after timer start',
      );
      expect(timerDelta.inMilliseconds, inInclusiveRange(1200, 4400));
      await j.control('next');
      await j.playing('Island from Above');
      expect(feed.isInPictureInPicture || feed.backgroundAudioEnabled, isFalse);
      await j.back();
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
