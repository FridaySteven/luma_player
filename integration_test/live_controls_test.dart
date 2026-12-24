import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/features/player/data/device_levels.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';

import 'support/journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Swipe device levels and mark a loop while the video plays',
    (tester) async {
      final j = Journey(tester);
      await j.launch();
      await j.sorted();
      await j.open('Island from Above');
      final p = j.player;
      await j.paused();
      await j.seek(4000);
      const device = DeviceLevels();
      const light = DeviceLevel.brightness;
      const audio = DeviceLevel.volume;
      final startLight = await device.read(light);
      final startVolume = await device.read(audio);
      final gain = p.feed.volume;
      j.step('Initial brightness $startLight, media volume $startVolume');
      addTearDown(() async {
        if (startVolume != null) await device.write(audio, startVolume);
        await device.restore();
      });

      Future<void> slide(
        DeviceLevel level, {
        required bool up,
        bool locked = false,
        bool playing = false,
      }) async {
        final x = level == light ? .22 : .78;
        final surface = tester.renderObject<RenderBox>(j.key('gesture-plane'));
        Offset point(double y) => surface.localToGlobal(
          Offset(surface.size.width * x, surface.size.height * y),
        );
        final from = point(up ? .60 : .37);
        final to = point(up ? .37 : .60);
        await tester.timedDragFrom(
          from,
          to - from,
          const Duration(milliseconds: 295),
        );
        await j.wait(180);
        if (!locked) {
          await j.until(
            () => j.key('level-${level.name}').evaluate().isNotEmpty,
            '$level feedback',
            seconds: 2,
          );
        }
        expect(p.intended, playing);
        if (!playing) expect(p.positionMs, closeTo(4000, 400));
        expect(p.feed.volume, gain);
      }

      for (final level in [light, audio]) {
        final initial = await device.read(level);
        final increase = (initial ?? .4) < .55;
        await slide(level, up: increase);
        final moved = await device.read(level);
        j.step('$level initial=$initial first=$moved');
        if (Platform.isIOS && moved == initial) {
          final message = level == light
              ? 'Brightness control unavailable'
              : 'Volume control unavailable on this output';
          expect(find.text(message), findsOneWidget);
          expect(j.gestures.levels.value, (level: level, value: null));
          await slide(level, up: !increase);
          expect(await device.read(level), initial);
          expect(find.text(message), findsOneWidget);
          j.step(
            '$level is fixed in Simulator. Both directions reported unavailable.',
          );
          continue;
        }
        expect(initial, isNotNull);
        if (initial == null) fail('Missing native $level baseline');
        expect(moved, isNotNull);
        expect(
          moved!,
          increase ? greaterThan(initial + .08) : lessThan(initial - .08),
        );
        await slide(level, up: !increase);
        final reversed = (await device.read(level))!;
        expect(
          reversed,
          increase ? lessThan(moved - .08) : greaterThan(moved + .08),
        );
        if (level == light) {
          expect(await device.read(audio), startVolume);
          await slide(light, up: increase);
        }
        j.step('$level reversed=$reversed');
      }

      await j.wait(900);
      await j.control('lock-controls');
      final lockedLight = await device.read(light);
      final lockedVolume = await device.read(audio);
      for (final level in [light, audio]) {
        await slide(level, up: true, locked: true);
        expect(j.key('level-${level.name}'), findsNothing);
      }
      expect(await device.read(light), lockedLight);
      expect(await device.read(audio), lockedVolume);
      if (!j.hit(j.key('unlock-controls'))) await j.screenTap();
      await j.tap(j.key('unlock-controls'));
      j.step(
        'Screen lock blocked both level controls and preserved the playhead',
      );

      await j.control('center-play', ms: 180);
      await j.playing('Island from Above');
      final native = await p.feed.readPosition();
      expect(native, isNotNull);
      final pause = p.pauseRevision;
      // A tablet can rotate the whole Flutter viewport while the host window
      // remains portrait. Measure alignment in the displayed player's axes.
      void expectQuickControls() {
        final surface = tester.renderObject<RenderBox>(j.key('gesture-plane'));
        Offset center(String key) =>
            surface.globalToLocal(tester.getCenter(j.key(key)));
        final speed = center('speed');
        final a = center('mark-a');
        final b = center('mark-b');
        expect(a.dy, closeTo(speed.dy, 1));
        expect(b.dy, closeTo(speed.dy, 1));
        expect(a.dx - speed.dx, closeTo(48, 1));
        expect(b.dx - a.dx, closeTo(48, 1));
      }

      expectQuickControls();
      await j.tap(j.key('mark-a'), ms: 150);
      await j.until(() => p.pendingMark != null, 'mark A');
      final first = p.pendingMark!;
      expect(first.point, SectionPoint.a);
      expect(first.ms, closeTo(native!.inMilliseconds, 600));
      expect(j.key('flag-A'), findsOneWidget);
      expect(p.intended, isTrue);
      expect(p.pauseRevision, pause);
      expect(find.byType(RangeSlider), findsNothing);
      await j.wait(3320);
      expect(j.hit(j.key('mark-b')), isTrue);
      expect(p.positionMs, greaterThan(first.ms + 1800));
      final beforeB = (await p.feed.readPosition())!;
      await j.tap(j.key('mark-b'), ms: 175);
      await j.until(
        () => p.section != null && p.frame.isPlaying,
        'loop playing',
      );
      final range = p.section!;
      expect(p.pauseRevision, pause);
      expect(range.startMs, first.ms);
      expect(range.endMs, closeTo(beforeB.inMilliseconds, 600));
      expect(j.key('flag-A'), findsOneWidget);
      expect(j.key('flag-B'), findsOneWidget);
      expect(p.pendingMark, isNull);
      j.step(
        'Live marks ${range.startMs}–${range.endMs} ms without pausing or opening a sheet',
      );

      var previous = p.frame.position.inMilliseconds;
      var wraps = 0;
      await j.until(
        () {
          final now = p.frame.position.inMilliseconds;
          if (previous - now > 1400) wraps++;
          previous = now;
          return wraps == 2;
        },
        'two wraps from B to A',
        seconds: 16,
      );
      await j.control('clear-loop');
      expect(p.section, isNull);
      expect(p.intended, isTrue);
      expect(j.key('flag-A'), findsNothing);
      expect(j.key('flag-B'), findsNothing);
      await j.paused();
      await j.seek(2000);
      await j.control('mark-a');
      await j.control('mark-b');
      expect(p.pendingMark?.point, SectionPoint.a);
      expect(p.section, isNull);
      expect(p.intended, isFalse);
      expect(find.text('B must be at least 0.5 s after A'), findsOneWidget);
      await j.control('clear-mark');
      expect(p.pendingMark, isNull);
      await j.control('mark-b');
      await j.seek(900);
      await j.control('mark-a');
      expect(p.section?.length, greaterThan(500));
      expect(p.intended, isFalse);
      await j.control('clear-loop');
      j.step(
        'Verified two loops, clear, minimum gap, reverse placement and paused intent',
      );
      bool wide() {
        final size = tester.getSize(j.key('gesture-plane'));
        return size.width > size.height;
      }

      if (!wide()) await j.control('rotate', ms: 1200);
      await j.until(wide, 'landscape playback');
      await j.control('center-play');
      await j.playing('Island from Above');
      await j.screenTap();
      expect(j.hit(j.key('mark-a')), isFalse);
      final before = p.positionMs;
      final beforePause = p.pauseRevision;
      final elapsed = Stopwatch()..start();
      for (final level in [light, audio]) {
        final baseline = await device.read(level);
        await slide(level, up: (baseline ?? .4) < .55, playing: true);
        expect(j.hit(j.key('mark-a')), isFalse);
        expect(j.gestures.levels.value?.level, level);
        if (Platform.isAndroid) {
          expect(await device.read(level), isNot(baseline));
        }
      }
      expect(
        p.positionMs - before,
        inInclusiveRange(100, elapsed.elapsedMilliseconds + 750),
      );
      expect(p.pauseRevision, beforePause);
      await j.show();
      expectQuickControls();
      await j.control('mark-a');
      expect(p.pendingMark?.point, SectionPoint.a);
      await j.control('clear-mark');
      expect(p.pendingMark, isNull);
      j.step(
        'Landscape swipes with controls hidden preserved playback. A remained beside speed.',
      );
      if (startVolume != null) await device.write(audio, startVolume);
      await j.back();
      expect(await device.read(light), startLight);
      expect(await device.read(audio), startVolume);
      await device.restore();
      j.step('Library brightness matches the original level');
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
