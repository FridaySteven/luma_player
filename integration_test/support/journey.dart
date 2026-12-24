import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/bloc/library_bloc.dart';
import 'package:luma_player/features/library/presentation/screens/library_page.dart';
import 'package:luma_player/features/player/presentation/player_session.dart';
import 'package:luma_player/features/player/presentation/widgets/video_gestures.dart';
import 'package:luma_player/main.dart' as app;

/// Drives the real app. No test replacements for the library, database or player.
final class Journey {
  Journey(this.tester);

  final WidgetTester tester;
  final _library = find.byType(LibraryViewBody);
  final _video = find.byType(VideoGestures);

  LibraryBloc get bloc => tester.element(_library).read<LibraryBloc>();
  LibraryState get state => bloc.state;
  VideoGestures get gestures => tester.widget<VideoGestures>(_video);
  PlayerSession get player => gestures.player;
  bool get onPlayer => _video.evaluate().isNotEmpty;
  bool get onLibrary => _library.evaluate().isNotEmpty;
  Finder key(String id) => find.byKey(Key(id));
  bool hit(Finder where) => where.hitTestable().evaluate().isNotEmpty;
  Finder tile(LocalVideo item) => key('video-${item.id}');
  LocalVideo item(String title) =>
      state.items.firstWhere((v) => v.title == title);

  Future<void> wait(int ms) async {
    final timer = Stopwatch()..start();
    do {
      await tester.pump(const Duration(milliseconds: 48));
    } while (timer.elapsedMilliseconds < ms);
  }

  Future<void> until(
    bool Function() check,
    String what, {
    int seconds = 10,
  }) async {
    final timer = Stopwatch()..start();
    while (!check()) {
      if (timer.elapsed.inSeconds > seconds) {
        final detail = onPlayer
            ? '${player.video.id} ${player.frame.phase} ${player.problem} '
                  'position=${player.positionMs} frame=${player.frame.position}, '
                  'ready=${player.ready} playing=${player.intended} '
                  'failure=${player.frame.failure}'
            : onLibrary
            ? '${state.access} ${state.items.length} items busy=${state.busy}'
            : 'no active route';
        fail('Timed out waiting for $what. $detail');
      }
      await tester.pump(const Duration(milliseconds: 70));
    }
  }

  void step(String label) => debugPrint('LUMA TEST — $label');

  Future<void> launch() async {
    await app.main();
    await tester.pump();
    await until(
      () => onLibrary && !state.busy && state.access.readable,
      'access to seeded virtual library',
      seconds: 35,
    );
    await wait(400);
    expect(state.failed, isFalse);
    expect(
      state.items.map((v) => v.title),
      containsAll([
        'Island from Above',
        'Canyon at Noon',
        'High Tide',
        'Wildflower Walk',
      ]),
    );
    step('Scanned ${state.items.length} local videos');
  }

  Future<void> tap(Finder finder, {int ms = 370, bool scroll = false}) async {
    await until(() => finder.evaluate().isNotEmpty, 'widget $finder');
    if (scroll && !hit(finder)) {
      await tester.ensureVisible(finder.first);
      await wait(250);
    }
    await until(() => hit(finder), 'enabled target $finder', seconds: 5);
    await tester.tap(finder.hitTestable().first);
    await wait(ms);
  }

  Future<void> label(String text, {int ms = 470}) =>
      tap(find.text(text), ms: ms, scroll: true);

  Future<void> tip(String tip, {int ms = 420}) =>
      tap(find.byTooltip(tip), ms: ms, scroll: true);

  Future<void> sorted() async {
    await tip('List view');
    await tip('Sort by');
    await label('Title A–Z');
    expect(state.view, LibraryView.list);
    expect(state.order, LibraryOrder.title);
  }

  Future<void> open(String title, {bool fresh = true}) async {
    final movie = item(title);
    if (fresh && state.history[movie.id]?.inProgress == true) {
      await tap(key('options-${movie.id}'), scroll: true);
      await label('Play from start');
    } else {
      await tap(tile(movie), scroll: true);
    }
    await playing(title);
  }

  Future<void> playing(String title) async {
    await until(
      () =>
          onPlayer &&
          player.video.title == title &&
          player.canSeek &&
          player.frame.isPlaying &&
          player.frame.renderedFrames >= 2,
      'rendered and advancing frames for $title',
      seconds: 22,
    );
    final p = player;
    step(
      '$title ${p.frame.renderedFrames} frames at ${p.positionMs}ms '
      'alternative=${p.frame.usedAlternative}',
    );
  }

  Offset point(double x, double y) {
    final box = tester.getRect(key('gesture-plane'));
    return box.topLeft + Offset(box.width * x, box.height * y);
  }

  Future<void> screenTap() async {
    await tester.tapAt(point(.28, .39));
    await wait(540);
  }

  Future<void> show() async {
    // Apply the pointer-up state after a fast-forward hold before deciding
    // whether a tap is needed. A tap during restoration would hide the overlay.
    await tester.pump(const Duration(milliseconds: 65));
    if (!hit(key('more'))) await screenTap();
    await until(() => hit(key('more')), 'playback controls');
  }

  Future<void> control(String name, {int ms = 270}) async {
    await show();
    await tap(key(name), ms: ms);
  }

  Future<void> tool(String name) async {
    await control('more', ms: 510);
    await label(name, ms: 700);
  }

  Future<void> back() async {
    await control('player-back', ms: 575);
    await until(() => onLibrary && !state.busy && !onPlayer, 'library return');
  }

  Future<void> paused() async {
    if (player.intended) await control('center-play');
    await until(() => !player.frame.isPlaying && !player.intended, 'pause');
  }

  Future<void> seek(int ms) async {
    player.seek(ms);
    await at(ms);
  }

  Future<void> at(int ms, {int tolerance = 500}) async {
    await until(
      () => (player.frame.position.inMilliseconds - ms).abs() <= tolerance,
      'native position near $ms ms',
      seconds: 8,
    );
  }
}
