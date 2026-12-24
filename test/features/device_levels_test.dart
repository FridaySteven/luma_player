import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/app/localization/generated/app_localizations.dart';
import 'package:luma_player/features/player/data/device_levels.dart';
import 'package:luma_player/features/player/presentation/level_controller.dart';
import 'package:luma_player/features/player/presentation/widgets/level_feedback.dart';
import 'package:luma_player/features/player/presentation/widgets/video_gestures.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.nativevideo.luma/levels');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const light = DeviceLevel.brightness;
  const volume = DeviceLevel.volume;

  late LevelController levels;
  late Map<String, double> actual;
  late List<MethodCall> calls;
  late List<String> writes;
  Future<double?> Function(MethodCall)? intercept;
  setUp(() {
    levels = LevelController();
    actual = {'brightness': .4, 'volume': .6};
    calls = [];
    writes = [];
    intercept = null;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      if (intercept != null) return intercept!(c);
      final name = c.arguments['level'] as String?;
      if (name == null) return null;
      if (c.method == 'write') {
        writes.add(name);
        actual[name] = c.arguments['value'] as double;
      }
      return actual[name];
    });
  });
  tearDown(() {
    levels.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'Reversing at a limit responds immediately without redundant writes',
    (t) async {
      levels.move(volume, .65);
      await t.pump();
      expect(actual['volume'], 1);
      levels.move(volume, .85);
      await t.pump();
      expect(writes, ['volume']);
      levels.move(volume, .78);
      await t.pump();
      expect(actual['volume'], closeTo(.93, .001));
      levels.end();
      levels.move(light, -.65);
      await t.pump();
      expect(actual['brightness'], .01);
      levels.move(light, -.84);
      await t.pump();
      expect(writes.where((name) => name == 'brightness'), hasLength(1));
      levels.move(light, -.80);
      await t.pump();
      expect(actual['brightness'], closeTo(.05, .001));
      levels.cancel();
    },
  );

  testWidgets(
    'Last drag position wins, including release during a delayed read',
    (t) async {
      final read = Completer<double?>();
      final write = Completer<double?>();
      intercept = (c) => c.method == 'read' ? read.future : write.future;
      levels.move(light, .1);
      for (int i = 0; i < 90; i++) {
        levels.move(light, i * .002);
      }
      levels.move(light, .29);
      expect(calls, hasLength(1));
      levels.end();
      read.complete(.3);
      await t.pump();
      expect(calls, hasLength(2));
      expect(calls.last.arguments['value'] as double, closeTo(.59, .001));
      write.complete(.58);
      await t.pump();
      expect(levels.value, (level: light, value: .58));
      await t.pump(const Duration(milliseconds: 850));
      expect(levels.value, isNull);
      levels.release();
      expect(calls.last.method, 'restore');
    },
  );

  testWidgets(
    'Coalesces writes, clamps values, and reads fresh hardware levels',
    (t) async {
      final slow = Completer<double?>();
      intercept = (c) async {
        if (c.method == 'read') return .45;
        if (calls.length == 2) return slow.future;
        return c.arguments['value'] as double;
      };
      levels.move(volume, .2);
      await t.pump();
      for (var i = 0; i < 80; i++) {
        levels.move(volume, -i * .01);
      }
      await t.pump();
      expect(calls, hasLength(2));
      slow.complete(.65);
      await t.pump();
      expect(calls, hasLength(3));
      expect(levels.value, (level: volume, value: 0.0));
      levels.end();
      intercept = null;
      actual['volume'] = .88;
      levels.move(volume, .33);
      await t.pump();
      expect(actual['volume'], 1);
      levels.end();
      await t.pump(const Duration(seconds: 1));
      expect(calls.where((c) => c.method == 'read'), hasLength(2));
    },
  );

  testWidgets(
    'An abandoned drag cannot write after backgrounding or overwrite a later HUD',
    (t) async {
      final initial = Completer<double?>();
      intercept = (c) async => c.method == 'read' ? initial.future : null;
      levels.move(light, .2);
      levels.release();
      intercept = null;
      levels.move(volume, -.35);
      initial.complete(.34);
      await t.pump();
      expect(writes, ['volume']);
      expect(levels.value, (level: volume, value: .25));
      expect(actual['brightness'], .4);
      expect(calls.where((c) => c.method == 'restore'), hasLength(1));
      levels.release();
      levels.release();
      expect(calls.where((c) => c.method == 'restore'), hasLength(2));
    },
  );

  testWidgets(
    'Unavailable routes report once without pretending the device changed',
    (t) async {
      intercept = (_) async => throw PlatformException(code: 'fixed');
      await t.pumpWidget(
        MaterialApp(
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: LevelIndicator(levels)),
        ),
      );
      levels.move(volume, .1);
      await t.pumpAndSettle();
      for (var i = 0; i < 24; i++) {
        levels.move(volume, .3);
      }
      expect(calls, hasLength(1));
      expect(
        find.text('Volume control unavailable on this output'),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      levels.end();
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(levels.value, isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'A drag locks to its starting side and axis. Pinch and lock cannot change levels',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(400, 800);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final feed = TestFeed();
      final p = session(feed: feed);
      addTearDown(p.dispose);
      await p.start();
      feed.report(10500);
      final seeks = <int>[];
      final zooms = <ViewTransform>[];
      Widget app(bool locked) => MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              VideoGestures(
                player: p,
                locked: locked,
                levels: levels,
                onTap: () {},
                onHolding: (_) {},
                onDoubleSeek: (_) {},
                onScrub: (target, commit) {
                  if (commit && target != null) seeks.add(target);
                },
                onTransform: zooms.add,
                transform: const ViewTransform(),
                picture: const Size(400, 800),
                child: const SizedBox.expand(),
              ),
              LevelIndicator(levels),
            ],
          ),
        ),
      );
      await t.pumpWidget(app(false));
      await t.pumpAndSettle();
      final left = await t.startGesture(const Offset(105, 450));
      await left.moveBy(const Offset(0, -60));
      await left.moveBy(const Offset(0, -50));
      await t.pumpAndSettle();
      expect(actual['brightness'], greaterThan(.4));
      expect(find.byKey(const Key('level-brightness')), findsOneWidget);
      expect(find.text('61%'), findsOneWidget);
      await left.moveBy(const Offset(215, -10));
      await left.up();
      await t.pump();
      expect(writes.toSet(), {'brightness'});
      expect(actual['volume'], .6);
      expect(seeks, isEmpty);
      final brightness = actual['brightness'];
      await t.dragFrom(const Offset(308, 310), const Offset(0, 156));
      await t.pumpAndSettle();
      expect(actual['volume'], closeTo(.3, .001));
      expect(actual['brightness'], brightness);
      expect(find.byKey(const Key('level-volume')), findsOneWidget);
      final count = calls.length;
      final horizontal = await t.startGesture(const Offset(110, 400));
      await horizontal.moveBy(const Offset(45, 0));
      await horizontal.moveBy(const Offset(75, 0));
      await horizontal.moveBy(const Offset(0, -210));
      await horizontal.up();
      await t.pump();
      expect(seeks.single, greaterThan(10500));
      final first = await t.startGesture(const Offset(80, 390), pointer: 10);
      final second = await t.startGesture(const Offset(300, 390), pointer: 11);
      await first.moveBy(const Offset(-50, -120));
      await second.moveBy(const Offset(40, 110));
      await first.moveBy(const Offset(0, -50));
      await second.up();
      await first.moveBy(const Offset(0, 135));
      await first.up();
      await t.pump();
      expect(zooms, isNotEmpty);
      expect(calls, hasLength(count));
      expect(seeks, hasLength(1));
      await t.pumpWidget(app(true));
      for (final x in [64.0, 340.0]) {
        await t.dragFrom(Offset(x, 420), const Offset(0, -180));
      }
      await t.pump(const Duration(seconds: 2));
      expect(calls, hasLength(count));
      expect(seeks, hasLength(1));
      levels.cancel();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
