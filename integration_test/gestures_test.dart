import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/core/widgets/orientation_host.dart';
import 'package:luma_player/features/player/presentation/widgets/video_gestures.dart';

import 'support/journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Single and multi-touch, locks, orientation, timer and repeat section',
    (tester) async {
      final j = Journey(tester);
      await j.launch();
      await j.sorted();
      await j.open('Island from Above');
      final p = j.player;
      await j.paused();
      await j.show();
      final center = j.key('center-play');
      void expectTopCenter(Finder badge) {
        final plane = tester.renderObject<RenderBox>(j.key('gesture-plane'));
        final location = plane.globalToLocal(tester.getCenter(badge));
        final insets = MediaQuery.paddingOf(
          tester.element(j.key('gesture-plane')),
        );
        expect(
          location.dx,
          closeTo((plane.size.width + insets.left - insets.right) / 2, 1),
        );
        expect(location.dy, lessThan(plane.size.height / 2));
        expect(location.dy, greaterThan(insets.top));
      }

      await tester.tap(center);
      await tester.pump();
      expect(p.intended, isTrue, reason: 'First center tap acts immediately');
      await j.wait(85);
      await tester.tap(center);
      await tester.pump();
      expect(
        p.intended,
        isFalse,
        reason: 'Second center tap pauses immediately',
      );
      await j.until(() => !p.frame.isPlaying, 'native pause after quick taps');
      j.step('Immediate play and pause on two quick center taps verified');
      await j.seek(12000);
      await j.show();
      await j.screenTap();
      expect(j.hit(j.key('center-play')), isFalse);
      await j.screenTap();
      expect(j.hit(j.key('center-play')), isTrue);

      Future<void> twice(double side) async {
        await tester.tapAt(j.point(side, .44));
        await j.wait(75);
        await tester.tapAt(j.point(side, .44));
        await j.wait(350);
      }

      await twice(.23);
      await j.at(7000);
      await twice(.76);
      await j.at(12000);
      for (final side in [.76, .23]) {
        for (var i = 0; i < 5; i++) {
          await tester.tapAt(j.point(side, .44));
          await tester.pump(const Duration(milliseconds: 55));
        }
        await j.at(side > .5 ? 32000 : 12000);
        expect(find.text(side > .5 ? '+20 s' : '−20 s'), findsOneWidget);
        expectTopCenter(j.key('player-feedback'));
        await j.wait(370);
      }
      expect(p.intended, isFalse);
      // The return drag starts directly on the center play control.
      final from = j.point(.25, .5);
      final to = j.point(.5, .5);
      final scrub = await tester.startGesture(from);
      await scrub.moveTo(Offset.lerp(from, to, .5)!);
      await tester.pump(const Duration(milliseconds: 55));
      await scrub.moveTo(to);
      await j.until(
        () =>
            j.hit(j.key('seek-rail')) &&
            j.key('seek-feedback').evaluate().isNotEmpty,
        'seek feedback',
      );
      expectTopCenter(j.key('seek-feedback'));
      expect(j.key('center-play'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(p.frame.position.inMilliseconds, closeTo(12000, 400));
      await scrub.up();
      await j.at(21500, tolerance: 1000);
      expect(j.key('seek-feedback'), findsNothing);
      await tester.timedDragFrom(
        to,
        from - to,
        const Duration(milliseconds: 420),
      );
      await j.at(12000, tolerance: 1300);
      j.step('Tap, double tap ±5s and horizontal seeking verified');

      await j.control('speed', ms: 475);
      expect(find.text('0.1×'), findsOneWidget);
      expect(find.text('4×'), findsOneWidget);
      await j.label('1.25×');
      Future<void> checkBadge() async {
        final badge = j.key('fast-forward-badge');
        await j.until(() => badge.evaluate().isNotEmpty, '2× feedback');
        // Large screens can rotate the Flutter viewport independently of
        // the host window. Compare coordinates in the picture's own axes.
        final surface = tester.renderObject<RenderBox>(j.key('gesture-plane'));
        final inset = MediaQuery.paddingOf(
          tester.element(j.key('gesture-plane')),
        );
        final corner = surface.globalToLocal(tester.getBottomRight(badge));
        expect(
          surface.size.width - corner.dx,
          closeTo(inset.right.clamp(12, double.infinity), 1),
        );
        expect(
          surface.size.height - corner.dy,
          closeTo(inset.bottom.clamp(10, double.infinity), 1),
        );
        expect(
          find.descendant(of: badge, matching: find.text('2×')),
          findsOneWidget,
        );
        expect(j.hit(j.key('center-play')), isFalse);
      }

      for (final side in [.24, .76]) {
        final finger = await tester.startGesture(j.point(side, .43));
        await j.until(
          () => p.feed.isFastForwarding && p.frame.isPlaying,
          'hold to play',
        );
        expect(p.feed.speed, 2);
        await checkBadge();
        await j.wait(225);
        await finger.up();
        await j.until(
          () => !p.feed.isFastForwarding && !p.intended && !p.frame.isPlaying,
          'release back to pause',
        );
        expect(p.feed.speed, 1.25);
        await j.wait(400);
        expect(j.key('fast-forward-badge'), findsNothing);
      }
      await j.control('bottom-play');
      final hold = await tester.startGesture(j.point(.75, .42));
      await j.until(
        () => p.feed.isFastForwarding,
        'temporary speed while playing',
      );
      await checkBadge();
      await hold.up();
      await j.until(
        () => !p.feed.isFastForwarding && p.intended && p.frame.isPlaying,
        'restore play',
      );
      expect(p.feed.speed, 1.25);
      await j.paused();
      await j.wait(400);
      j.step(
        'Temporary 2× on both sides restores play state and selected speed',
      );

      await j.seek(5000);
      final anchor = j.point(.54, .37);
      final swipe = await tester.startGesture(anchor);
      await j.until(() => p.holding && p.frame.isPlaying, 'speed strip');
      for (final step in [
        (-36.0, .25),
        (-70.0, .1),
        (0.0, 2.0),
        (34.0, 3.0),
        (70.0, 4.0),
      ]) {
        await swipe.moveTo(anchor + Offset(step.$1, 0));
        await tester.pump(const Duration(milliseconds: 80));
        expect(p.feed.speed, step.$2);
      }
      await swipe.moveBy(const Offset(0, 76));
      await swipe.up();
      await j.until(
        () =>
            p.speedLocked &&
            !p.holding &&
            j.key('speed-lock-badge').evaluate().isNotEmpty,
        'locked 4× with a visible badge',
      );
      expect(j.key('speed-lock-badge'), findsOneWidget);
      expect(p.feed.speed, 4);
      final lockedAt = p.frame.position;
      await j.until(
        () => p.frame.position > lockedAt + const Duration(seconds: 1),
        'locked playback advances',
      );
      final unlock = await tester.startGesture(anchor);
      await j.until(() => p.holding, 'hold the locked speed');
      await unlock.moveBy(const Offset(0, 72));
      await unlock.up();
      await j.until(
        () =>
            !p.speedLocked &&
            !p.intended &&
            !p.frame.isPlaying &&
            j.key('speed-lock-badge').evaluate().isEmpty,
        'unlock restores pause',
      );
      expect(p.feed.speed, 1.25);
      expect(j.key('speed-lock-badge'), findsNothing);
      await j.show();
      j.step(
        'Five temporary rates, lock, unlock and rapid five-tap runs verified',
      );

      Future<void> two(double a, double b, double da, double db) async {
        final left = await tester.startGesture(j.point(a, .43));
        final right = await tester.startGesture(j.point(b, .43));
        for (var i = 1; i <= 8; i++) {
          await left.moveTo(j.point(a + da * i / 8, .43));
          await right.moveTo(j.point(b + db * i / 8, .43));
          await tester.pump(const Duration(milliseconds: 28));
        }
        await right.up();
        await left.up();
        await j.wait(320);
      }

      final semantics = tester.ensureSemantics();
      try {
        // Activate the whole named switch using the platform accessibility
        // path. The video and the time control must be reachable on return.
        await j.control('more', ms: 560);
        final fill = find.semantics.byLabel('Fill screen');
        expect(fill, findsOne);
        tester.semantics.tap(fill);
        await j.wait(1950);
        expect(find.semantics.byLabel('Go to time'), findsOne);
        expect(
          tester.getSemantics(j.key('center-play')),
          isSemantics(isButton: true, hasTapAction: true),
        );
        await j.control('more', ms: 560);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Fill screen')),
          isSemantics(isToggled: true),
        );
        await j.label('Fill screen', ms: 1900);
        expect(find.semantics.byLabel('Go to time'), findsOne);
        expect(j.hit(j.key('center-play')), isTrue);
        j.step(
          'Fill screen via accessibility and touch restored player actions',
        );
      } finally {
        semantics.dispose();
      }

      final before = p.positionMs;
      await two(.32, .68, -.23, .23);
      expect(j.gestures.transform.scale, greaterThan(1.35));
      final offset = j.gestures.transform.offset.dx;
      await two(.25, .65, .14, .14);
      expect(j.gestures.transform.offset.dx, greaterThan(offset + 15));
      expect(p.positionMs, closeTo(before, 120));
      final originalZoom = j.gestures.transform.scale;
      await two(.15, .85, .12, -.12);
      expect(j.gestures.transform.scale, lessThan(originalZoom));
      await j.show();
      if (j.gestures.transform.scale > 1.005) await j.tip('Reset zoom');
      expect(j.gestures.transform.scale, 1);
      await j.control('lock-controls');
      expect(j.gestures.locked, isTrue);
      expect(j.hit(j.key('bottom-play')), isFalse);
      await twice(.72);
      await tester.dragFrom(j.point(.24, .43), const Offset(108, 0));
      await two(.32, .68, -.19, .19);
      expect(p.positionMs, closeTo(before, 130));
      expect(j.gestures.transform.scale, 1);
      if (!j.hit(j.key('unlock-controls'))) await j.screenTap();
      await j.tap(j.key('unlock-controls'));
      expect(j.gestures.locked, isFalse);
      j.step('Two-finger zoom, reposition, reset and controller lock verified');

      Orientation direction() =>
          MediaQuery.orientationOf(tester.element(find.byType(VideoGestures)));
      final host = tester.state<OrientationHostState>(
        find.byType(OrientationHost),
      );
      final initial = direction();
      await j.tool('Lock orientation');
      expect(host.requested, initial);
      await j.tool('Lock orientation');
      expect(host.requested, isNull);
      await j.control('rotate', ms: 1200);
      await j.until(() => direction() != initial, 'orientation change');
      final plane = tester.renderObject<RenderBox>(j.key('gesture-plane'));
      final rotatedHold = await tester.startGesture(
        plane.localToGlobal(
          Offset(plane.size.width * .24, plane.size.height * .48),
        ),
      );
      await checkBadge();
      await rotatedHold.up();
      await j.until(
        () => !p.feed.isFastForwarding && !p.intended,
        'release rotated hold',
      );
      await j.wait(300);
      expect(j.key('fast-forward-badge'), findsNothing);
      j.step('Bottom-right 2× badge checked on both sides and after rotation');
      await j.tool('Gesture guide');
      await j.label('Done');
      await j.control('rotate', ms: 1200);
      await j.until(() => direction() == initial, 'orientation restored');
      await j.tool('Lock orientation');
      expect(host.requested, isNull);
      j.step('Orientation pin, rotate, landscape tools and return verified');

      await j.tool('Sleep timer');
      await j.label('15 min');
      await j.label('Start timer');
      expect(p.secondsLeft, inInclusiveRange(897, 900));
      await j.tool('Sleep timer');
      await j.label('Cancel timer');
      expect(p.deadline, isNull);
      await j.tool('Sleep timer');
      final custom = find.descendant(
        of: j.key('sleep-minutes'),
        matching: find.byType(TextField),
      );
      await tester.enterText(custom, '0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await j.wait(430);
      expect(find.text('Enter 1 to 720 minutes'), findsOneWidget);
      // Done relinquishes keyboard focus. Tap again before typing the correction.
      await j.tap(custom, ms: 340);
      await tester.enterText(custom, '1');
      await j.wait(350);
      expect(tester.widget<TextField>(custom).controller!.text, '1');
      expect(find.text('Enter 1 to 720 minutes'), findsNothing);
      await j.label('Start timer');
      await j.until(() => p.deadline != null, 'custom timer started');
      expect(p.secondsLeft, inInclusiveRange(57, 60));
      await j.control('center-play');
      await j.until(() => p.frame.isPlaying, 'running sleep timer');
      p.setSleep(const Duration(milliseconds: 925));
      await j.until(
        () => p.deadline == null && !p.intended && !p.frame.isPlaying,
        'sleep expiration',
      );
      await j.wait(120);
      expect(find.text('Sleep timer ended'), findsOneWidget);
      j.step(
        'Sleep presets, custom validation, cancellation and timed pause verified',
      );

      Future<void> enterSeconds(String value) async {
        final input = j.key('time-seconds');
        await j.tap(input, ms: 350);
        await tester.enterText(input, value);
        await j.wait(140);
        await j.tap(j.key('time-apply'), scroll: true, ms: 650);
      }

      await j.control('jump-to-time', ms: 500);
      await enterSeconds('5.6');
      await j.at(5600, tolerance: 230);
      expect(p.intended, isFalse);
      await j.tool('A–B repeat');
      expect(find.byType(RangeSlider), findsOneWidget);
      await j.tip('Set end here');
      await j.tip('Increase End', ms: 140);
      await j.tip('Increase End', ms: 140);
      await j.tip('Decrease Start', ms: 140);
      expect(
        tester.widget<RangeSlider>(j.key('repeat-range')).values.end -
            tester.widget<RangeSlider>(j.key('repeat-range')).values.start,
        2000,
      );
      await j.tap(j.key('adjust-start'), ms: 490);
      await enterSeconds('4.25');
      await j.tap(j.key('adjust-end'), ms: 490);
      await enterSeconds('6.25');
      final values = tester.widget<RangeSlider>(j.key('repeat-range')).values;
      expect(values.start, 4250);
      expect(values.end, 6250);
      j.step('Clock seek and exact A–B marks verified');
      expect(values.end - values.start, 2000);
      await j.label('Repeat section');
      await j.until(
        () => p.section != null && p.frame.isPlaying,
        'playing A–B',
      );
      final range = p.section!;
      expect(range.startMs, values.start.round());
      expect(range.endMs, values.end.round());
      var resets = 0;
      var last = p.frame.position.inMilliseconds;
      await j.until(
        () {
          final current = p.frame.position.inMilliseconds;
          if (last - current > 700) resets++;
          last = current;
          return resets >= 2;
        },
        'two section loops',
        seconds: 10,
      );
      expect(p.video.title, 'Island from Above');
      await j.paused();
      await j.tool('A–B repeat');
      await j.label('Clear section');
      expect(p.section, isNull);
      expect(p.intended, isFalse);
      j.step('A–B editor, two native timeline wraps and clear verified');
      await j.back();
      expect(host.requested, isNull);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
