import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:luma_player/app/localization/generated/app_localizations.dart';
import 'package:luma_player/app/theme/app_theme.dart';
import 'package:luma_player/core/widgets/app_checkbox.dart';
import 'package:luma_player/core/widgets/app_confirmation_dialog.dart';
import 'package:luma_player/core/widgets/orientation_host.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/bloc/library_bloc.dart';
import 'package:luma_player/features/library/presentation/screens/library_page.dart';
import 'package:luma_player/features/library/presentation/widgets/video_tiles.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:luma_player/features/player/presentation/level_controller.dart';
import 'package:luma_player/features/player/presentation/widgets/hold_speed_badge.dart';
import 'package:luma_player/features/player/presentation/widgets/player_chrome.dart';
import 'package:luma_player/features/player/presentation/widgets/player_tools.dart';
import 'package:luma_player/features/player/presentation/widgets/video_gestures.dart';

import '../support/fakes.dart';

const _wideName = LocalVideo(
  id: 'long',
  name: 'The longest title 2026 – chapter twenty-one in the mountains 🎬.mkv',
  addedMs: 100,
  durationMs: 41945000,
  width: 3840,
  height: 2160,
);

class _Window {
  const _Window(
    this.size,
    this.scale,
    this.language, [
    this.safe = EdgeInsets.zero,
  ]);
  final Size size;
  final double scale;
  final String language;
  final EdgeInsets safe;

  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.dark(),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    locale: Locale(language),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: safe,
        viewPadding: safe,
        textScaler: TextScaler.linear(scale),
      ),
      child: child!,
    ),
    home: child,
  );

  void apply(WidgetTester t) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  @override
  String toString() => '$size $language $scale×';
}

void main() {
  testWidgets(
    'Playback actions and switches have single named accessibility targets',
    (t) async {
      const window = _Window(Size(440, 960), 1, 'en');
      window.apply(t);
      final feed = TestFeed();
      final p = session(feed: feed);
      addTearDown(p.dispose);
      await p.start();
      feed.report(6000);
      p.setSleep(const Duration(minutes: 10));
      await t.pumpWidget(
        window.wrap(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => playbackTools(
                  context,
                  p,
                  lockedDirection: false,
                  fill: true,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      for (final name in ['Sleep timer', 'A–B repeat', 'Stop']) {
        final target = find.bySemanticsLabel(name);
        expect(target, findsOneWidget);
        expect(
          t.getSemantics(target),
          isSemantics(
            isButton: true,
            hasTapAction: true,
            isEnabled: true,
            isSelected: name == 'Stop' ? null : name == 'Sleep timer',
          ),
        );
      }
      for (final name in [
        'Background audio',
        'Lock orientation',
        'Fill screen',
      ]) {
        final target = find.bySemanticsLabel(name);
        expect(target, findsOneWidget);
        expect(
          t.getSemantics(target),
          isSemantics(
            hasToggledState: true,
            isToggled: name == 'Fill screen',
            hasTapAction: true,
          ),
        );
      }
      expect(
        t.getSemantics(find.bySemanticsLabel('Volume')),
        isSemantics(
          label: 'Volume',
          isSlider: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      p.stop();
      await t.pumpAndSettle();
      for (final name in ['A–B repeat', 'Stop']) {
        expect(
          t.getSemantics(find.bySemanticsLabel(name)),
          isSemantics(isEnabled: false, hasTapAction: false),
        );
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Center control reacts on release and quick taps never double-seek',
    (t) async {
      const window = _Window(Size(360, 780), 1, 'en');
      window.apply(t);
      final feed = TestFeed();
      final p = session(feed: feed);
      addTearDown(p.dispose);
      await p.start();
      feed.report(0, phase: FeedPhase.preparing, withFrame: false);
      final jumps = <int>[];
      final drags = <int>[];
      final levels = LevelController();
      addTearDown(levels.dispose);
      var toggles = 0;
      final chrome = PlayerChrome(
        player: p,
        onBack: () {},
        onMenu: () {},
        onTool: (_) {},
        onMark: (_) {},
        onRotate: () {},
        onScrub: (_, _) {},
        scrubTarget: null,
        zoom: 1,
        resetZoom: () {},
        quality: null,
      );
      await t.pumpWidget(
        window.wrap(
          Scaffold(
            body: ListenableBuilder(
              listenable: p,
              builder: (context, _) => VideoGestures(
                levels: levels,
                player: p,
                locked: false,
                onTap: () => toggles++,
                onDoubleSeek: jumps.add,
                onHolding: (_) {},
                onScrub: (value, commit) {
                  if (commit && value != null) drags.add(value);
                },
                onTransform: (_) {},
                transform: const ViewTransform(),
                picture: window.size,
                child: chrome.centerButton(context, window.size),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final center = find.byKey(const Key('center-play'));
      expect(center, findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      feed.report(12000);
      await t.pump();
      final material = find
          .ancestor(of: center, matching: find.byType(Material))
          .first;
      expect(t.widget<Material>(material).color, Colors.transparent);
      expect(p.intended, isTrue);
      await t.tap(center);
      await t.pump(const Duration(milliseconds: 16));
      expect(
        p.intended,
        isFalse,
        reason: 'A visible control cannot wait for the double-tap timeout',
      );
      await t.pump(const Duration(milliseconds: 85));
      await t.tap(center);
      await t.pump(const Duration(milliseconds: 16));
      expect(p.intended, isTrue);
      expect(jumps, isEmpty);
      expect(toggles, 0);
      feed.report(12010, phase: FeedPhase.buffering);
      await t.pump(const Duration(milliseconds: 85));
      expect(center.hitTestable(), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.tap(center);
      await t.pump();
      expect(p.intended, isFalse);
      feed.report(12010);
      await t.pump();
      await t.tap(center);
      await t.pump();
      expect(p.intended, isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.drag(center, const Offset(100, 0));
      await t.pumpAndSettle();
      expect(drags.single, greaterThan(12000));
      expect(p.intended, isTrue);
      for (final x in [40.0, 320.0]) {
        await t.tapAt(Offset(x, 370));
        await t.pump(const Duration(milliseconds: 90));
        await t.tapAt(Offset(x, 370));
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(jumps, [-1, 1]);
      expect(toggles, 0);
      for (final x in [320.0, 40.0]) {
        for (var i = 0; i < 6; i++) {
          await t.tapAt(Offset(x, 370));
          await t.pump(const Duration(milliseconds: 36));
        }
        await t.pump(const Duration(milliseconds: 340));
      }
      expect(jumps.skip(2), [1, 2, 3, 4, 5, -1, -2, -3, -4, -5]);
      expect(toggles, 0);
      await t.tapAt(const Offset(35, 300));
      await t.pump(const Duration(milliseconds: 400));
      expect(toggles, 1);
    },
  );

  testWidgets('hold changes speed, locks once, unlocks and never seeks', (
    t,
  ) async {
    const window = _Window(
      Size(320, 568),
      1.8,
      'en',
      EdgeInsets.only(bottom: 26),
    );
    window.apply(t);
    final levels = LevelController();
    addTearDown(levels.dispose);
    final feed = TestFeed()..setSpeed(1.5);
    final p = session(feed: feed);
    addTearDown(p.dispose);
    await p.start();
    feed.report(12000);
    p.pause();
    await t.pumpWidget(
      window.wrap(
        Scaffold(
          body: ListenableBuilder(
            listenable: p,
            builder: (context, _) => VideoGestures(
              levels: levels,
              player: p,
              locked: false,
              onTap: () => fail('hold toggled controls'),
              onDoubleSeek: (_) => fail('hold double-tapped'),
              onHolding: (active) => active ? p.beginHold() : p.endHold(),
              onScrub: (_, _) => fail('hold started a scrub'),
              onTransform: (_) {},
              transform: const ViewTransform(),
              picture: window.size,
              child: IgnorePointer(
                child: !feed.isFastForwarding
                    ? const SizedBox.expand()
                    : HoldSpeedBadge(
                        speed: feed.speed,
                        expanded: p.holding,
                        locked: p.speedLocked,
                        controls: false,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
    const start = Offset(150, 220);
    Future<TestGesture> press() async {
      final gesture = await t.startGesture(start);
      await t.pump(const Duration(milliseconds: 600));
      return gesture;
    }

    final hand = await press();
    expect(feed.speed, 2);
    expect(p.intended, isTrue);
    expect(find.text('0.1×'), findsOneWidget);
    expect(find.text('4×'), findsOneWidget);
    final badge = find.byKey(const Key('fast-forward-badge'));
    expect(t.getBottomRight(badge).dy, closeTo(568 - 26, 1));
    for (final step in [
      (-36.0, .25),
      (-75.0, .1),
      (0.0, 2.0),
      (38.0, 3.0),
      (71.0, 4.0),
    ]) {
      await hand.moveTo(start + Offset(step.$1, 0));
      await t.pump();
      expect(feed.speed, step.$2);
    }
    await hand.moveBy(const Offset(0, 60));
    await hand.moveBy(const Offset(0, 70));
    await hand.up();
    await t.pump();
    expect(p.speedLocked, isTrue);
    expect(find.byKey(const Key('speed-lock-badge')), findsOneWidget);
    expect(find.text('4×'), findsOneWidget);
    expect(find.text('2×'), findsNothing);
    final unlock = await press();
    await unlock.moveBy(const Offset(0, 64));
    await unlock.up();
    await t.pump();
    expect(p.speedLocked, isFalse);
    expect(feed.speed, 1.5);
    expect(p.intended, isFalse);
    expect(badge, findsNothing);
    final cancelled = await press();
    await cancelled.moveBy(const Offset(0, 60));
    await cancelled.cancel();
    await t.pump();
    expect(p.speedLocked, isFalse);
    expect(feed.speed, 1.5);
    expect(levels.value, isNull);
    expect(feed.seeks, isEmpty);
    expect(t.takeException(), isNull);
  });

  for (final view in LibraryView.values) {
    testWidgets('confirm, cancel and batch delete from $view', (t) async {
      const window = _Window(Size(375, 812), 1, 'en');
      window.apply(t);
      final library = MemoryLibrary();
      final history = MemoryHistory()..view = view;
      final bloc = LibraryBloc(library, history);
      addTearDown(bloc.close);
      addTearDown(library.changed.close);
      await t.pumpWidget(
        window.wrap(
          BlocProvider.value(value: bloc, child: const LibraryViewBody()),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String value) => find.byKey(Key(value));
      Future<void> tap(Finder target) async {
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await tap(key('options-${movie.id}'));
      await tap(find.text('Delete video'));
      expect(find.byType(AppConfirmationDialog), findsOneWidget);
      expect(find.textContaining(movie.name), findsOneWidget);
      expect(library.deletions, isEmpty);
      await tap(find.text('Cancel'));
      expect(library.deletions, isEmpty);
      await t.longPress(key('video-${movie.id}'));
      await t.pumpAndSettle();
      expect(find.byType(AppCheckbox), findsNWidgets(4));
      expect(find.text('1 selected'), findsOneWidget);
      for (final video in [movie, other]) {
        final row = find.bySemanticsLabel(RegExp(RegExp.escape(video.title)));
        expect(
          t.getSemantics(row),
          isSemantics(
            isButton: true,
            isSelected: video == movie,
            hasTapAction: true,
          ),
        );
      }
      await tap(key('select-${other.id}'));
      expect(find.text('2 selected'), findsOneWidget);
      await tap(key('delete-selection'));
      expect(find.text('Delete 2 videos?'), findsOneWidget);
      await tap(find.text('Cancel'));
      expect(library.deletions, isEmpty);
      expect(find.text('2 selected'), findsOneWidget);
      await tap(key('delete-selection'));
      await tap(find.text('Delete'));
      expect(library.deletions.single, unorderedEquals([movie, other]));
      expect(library.videos, [silent]);
      expect(key('delete-selection'), findsNothing);
      await tap(key('options-${silent.id}'));
      await tap(find.text('Delete video'));
      await tap(find.text('Delete'));
      expect(library.deletions.last, [silent]);
      expect(find.text('No videos yet'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('selection follows filtered results and Back restores search', (
    t,
  ) async {
    const window = _Window(Size(320, 568), 1.3, 'en');
    window.apply(t);
    final library = MemoryLibrary();
    final bloc = LibraryBloc(library, MemoryHistory());
    addTearDown(bloc.close);
    addTearDown(library.changed.close);
    await t.pumpWidget(
      window.wrap(
        BlocProvider.value(value: bloc, child: const LibraryViewBody()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Search videos'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'o');
    await t.pumpAndSettle();
    await t.longPress(find.byKey(Key('video-${other.id}')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('select-all-videos')));
    await t.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(AppCheckbox), findsNothing);
    expect(bloc.state.query, 'o');
    expect(library.deletions, isEmpty);
    expect(t.takeException(), isNull);
  });

  for (final window in [
    const _Window(Size(320, 568), 1.5, 'en'),
    const _Window(
      Size(568, 320),
      1.3,
      'id',
      EdgeInsets.fromLTRB(42, 0, 42, 20),
    ),
    const _Window(Size(320, 300), 1.5, 'zh', EdgeInsets.only(bottom: 16)),
    const _Window(Size(512, 320), 1.5, 'en'),
    const _Window(Size(375, 300), 1.5, 'en', EdgeInsets.only(bottom: 16)),
    const _Window(
      Size(844, 390),
      2.0,
      'zh',
      EdgeInsets.fromLTRB(59, 0, 59, 28),
    ),
  ]) {
    testWidgets(
      'Quick marks stay beside speed with separated flags on $window',
      (t) async {
        window.apply(t);
        final feed = TestFeed();
        final p = session(feed: feed);
        await p.start();
        feed.report(21000);
        feed.setSpeed(.25);
        PlayerChrome toolbar() => PlayerChrome(
          player: p,
          onBack: () {},
          onMenu: () {},
          onTool: (_) => fail('Quick cues should not open a tool'),
          onRotate: () {},
          onScrub: (_, _) {},
          scrubTarget: null,
          zoom: 1,
          resetZoom: () {},
          quality: null,
          onMark: (point) async {
            if (point == null) {
              p.setSection(null);
            } else {
              await p.markPoint(point);
            }
          },
        );
        await t.pumpWidget(
          window.wrap(
            Scaffold(
              body: ListenableBuilder(
                listenable: p,
                builder: (context, _) {
                  final controls = toolbar();
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      controls.centerButton(context, window.size),
                      controls,
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        Finder key(String name) => find.byKey(Key(name));
        final labels = AppLocalizations.of(t.element(key('mark-a')));
        for (final label in [labels.abMarkA, labels.abMarkB]) {
          final target = find.bySemanticsLabel(label);
          expect(target, findsOneWidget);
          expect(
            t.getSemantics(target),
            isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
          );
        }
        final speed = t.getRect(key('speed'));
        final button = t.getRect(key('mark-a'));
        expect(button.center.dy, speed.center.dy);
        expect((button.left - speed.right).abs(), lessThan(10));
        expect(t.getSize(key('mark-a')), const Size(48, 48));
        final center = t.getRect(key('center-play'));
        expect(key('center-play').hitTestable(), findsOneWidget);
        expect(key('lock-controls').hitTestable(), findsOneWidget);
        expect(key('repeat').hitTestable(), findsOneWidget);
        for (final action in ['speed', 'mark-a', 'mark-b', 'seek-rail']) {
          final bounds = t.getRect(key(action));
          expect(
            center.overlaps(bounds),
            isFalse,
            reason: 'Center $center overlaps $action $bounds',
          );
        }
        await t.tap(key('mark-a'));
        await t.pumpAndSettle();
        expect(key('flag-A'), findsOneWidget);
        expect(key('flag-B'), findsNothing);
        expect(key('clear-mark').hitTestable(), findsOneWidget);
        expect(
          t.getCenter(key('clear-mark')).dx,
          closeTo(
            (window.size.width + window.safe.left - window.safe.right) / 2,
            1,
          ),
        );
        expect(p.intended, isTrue);
        feed.report(21500);
        await t.pump();
        await t.tap(key('mark-b'));
        await t.pump(const Duration(milliseconds: 80));
        expect(p.section?.length, 500);
        final a = t.getRect(key('flag-A'));
        final b = t.getRect(key('flag-B'));
        expect(a.overlaps(b), isFalse);
        expect(b.bottom, lessThan(t.getRect(key('bottom-play')).top));
        expect(t.getRect(key('seek-rail')).contains(b.center), isTrue);
        expect(t.takeException(), isNull);
        await t.tap(key('clear-loop'));
        await t.pumpAndSettle();
        expect(p.section, isNull);
        expect(key('mark-a').hitTestable(), findsOneWidget);
        expect(key('flag-A'), findsNothing);
        await t.pumpWidget(const SizedBox.shrink());
        p.dispose();
      },
    );
  }

  testWidgets('Private copies have a source marker and accessible name', (
    t,
  ) async {
    const window = _Window(Size(320, 568), 1.5, 'en');
    window.apply(t);
    final library = MemoryLibrary();
    addTearDown(library.changed.close);
    final copy = LocalVideo(
      id: 'copy',
      name: movie.name,
      path: '/private/movies/another.mp4',
      addedMs: DateTime.now().millisecondsSinceEpoch,
      durationMs: movie.durationMs,
    );
    for (final grid in [false, true]) {
      for (final video in [movie, copy]) {
        await t.pumpWidget(
          window.wrap(
            Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: grid ? 146 : 300,
                  child: VideoTile(
                    video: video,
                    library: library,
                    point: null,
                    grid: grid,
                    onTap: () {},
                    onMore: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final count = video.imported ? findsOneWidget : findsNothing;
        expect(find.byIcon(LucideIcons.folderOpen), count);
        expect(find.bySemanticsLabel(RegExp('Imported copy')), count);
        expect(find.text('NEW'), count);
      }
    }
  });

  for (final window in const [
    _Window(Size(320, 568), 1, 'en'),
    _Window(Size(360, 800), 1.35, 'zh', EdgeInsets.only(top: 28, bottom: 24)),
    _Window(Size(375, 812), 2, 'id', EdgeInsets.only(top: 54, bottom: 32)),
    _Window(Size(568, 320), 1.3, 'en', EdgeInsets.fromLTRB(42, 0, 42, 20)),
    _Window(Size(844, 390), 2, 'id', EdgeInsets.fromLTRB(59, 0, 59, 28)),
    _Window(Size(834, 1194), 1.15, 'en', EdgeInsets.only(top: 28, bottom: 20)),
    _Window(Size(1194, 834), 1.5, 'zh'),
  ]) {
    testWidgets('Library, controls and errors fit $window', (t) async {
      window.apply(t);
      final library = MemoryLibrary()
        ..videos = [_wideName, movie, other, silent];
      final history = MemoryHistory()..records[_wideName.id] = point;
      final bloc = LibraryBloc(library, history);
      addTearDown(bloc.close);
      addTearDown(library.changed.close);
      await t.pumpWidget(
        window.wrap(
          BlocProvider.value(value: bloc, child: const LibraryViewBody()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(ContinueCard), findsOneWidget);
      expect(t.takeException(), isNull);
      bloc.add(const ChooseLayout(LibraryView.grid));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (window.size.width < 370 && window.scale == 1) {
        final tiles = find.byType(VideoTile);
        expect(t.getTopLeft(tiles.at(1)).dy, t.getTopLeft(tiles.first).dy);
      }
      if (window.size.width == 834) {
        final grid = t.widget<SliverGrid>(find.byType(SliverGrid));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          4,
        );
        expect(
          t
              .widget<Text>(
                find.descendant(
                  of: find.byType(SliverGrid),
                  matching: find.text(_wideName.title),
                ),
              )
              .maxLines,
          2,
        );
      }
      bloc.add(const SearchVideos('absent'));
      await t.pumpAndSettle();
      expect(find.byType(VideoTile), findsNothing);
      expect(t.takeException(), isNull);

      final feed = TestFeed();
      final p = session(library: library, feed: feed);
      await p.start();
      feed.report(39000000, length: _wideName.durationMs);
      p.setSleep(const Duration(hours: 3));
      p.setSection(const RepeatSection(38800000, 39010000));
      feed.report(38800001, length: _wideName.durationMs);
      final chrome = PlayerChrome(
        player: p,
        onBack: () {},
        onMenu: () {},
        onTool: (_) {},
        onMark: (_) {},
        onRotate: () {},
        onScrub: (_, bool commit) {},
        scrubTarget: null,
        zoom: 2.5,
        resetZoom: () {},
        quality: 'Lower-resolution copy',
      );
      await t.pumpWidget(
        window.wrap(
          Scaffold(
            body: Stack(fit: StackFit.expand, children: [chrome]),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(
        find.byKey(const Key('bottom-play')).hitTestable(),
        findsOneWidget,
      );
      expect(find.byKey(const Key('rotate')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('more')).hitTestable(), findsOneWidget);
      p.problem = MediaProblem.unavailable;
      await t.pumpWidget(
        window.wrap(
          Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [chrome, UnavailableVideo(p)],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('next')).hitTestable(), findsOneWidget);
      await t.pumpWidget(window.wrap(Scaffold(body: PipPlaceholder(p))));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('return-from-pip')).hitTestable(),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      p.dispose();
    });

    testWidgets(
      'Playback options remain scrollable and dismissible at $window',
      (t) async {
        window.apply(t);
        final feed = TestFeed();
        final p = session(feed: feed);
        await p.start();
        feed.report(1000);
        await t.pumpWidget(
          window.wrap(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => playbackTools(
                    context,
                    p,
                    lockedDirection: false,
                    fill: false,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Open'));
        await t.pumpAndSettle();
        expect(find.byType(Slider), findsOneWidget);
        await t.ensureVisible(find.byType(Slider));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        p.dispose();
      },
    );
  }

  testWidgets(
    'Fallback orientation uses rotated insets and never rotates Android PiP',
    (t) async {
      const window = _Window(
        Size(380, 820),
        1,
        'en',
        EdgeInsets.fromLTRB(1, 35, 3, 21),
      );
      window.apply(t);
      await t.pumpWidget(
        window.wrap(const OrientationHost(child: SizedBox(key: Key('inside')))),
      );
      MediaQueryData data() =>
          MediaQuery.of(t.element(find.byKey(const Key('inside'))));
      final host = t.state<OrientationHostState>(find.byType(OrientationHost));
      host.setDirection(Orientation.landscape);
      await t.pump(const Duration(milliseconds: 790));
      expect(data().size, window.size.flipped);
      expect(data().padding, const EdgeInsets.fromLTRB(35, 3, 21, 1));
      host.setFloating(true);
      await t.pump();
      expect(data().size, window.size);
      host.setFloating(false);
      await t.pump();
      expect(data().size, window.size.flipped);
      host.setDirection(null);
      await t.pump();
      expect(data().size, window.size);
      expect(data().padding, window.safe);
    },
  );
}
