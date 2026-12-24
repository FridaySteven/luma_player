import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/core/time_label.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/bloc/library_bloc.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:luma_player/features/player/presentation/widgets/video_gestures.dart';

import '../support/fakes.dart';

void main() {
  test(
    'Clock entry preserves fractions and rejects invalid time components',
    () {
      expect(parseClock('2', '03', '08.004'), 7388004);
      expect(preciseTimeLabel(7388004), '2:03:08.004');
      expect(parseClock('', '1', '00,7'), 60700);
      expect(parseClock('0', '0', '1.25'), 1250);
      expect(parseClock('0', '0', '1.2345'), isNull);
      expect(parseClock('0', '60', '00'), isNull);
      expect(parseClock('0', '0', '60'), isNull);
      expect(parseClock('-1', '52', '31'), isNull);
      expect(parseClock('0', '0', ''), isNull);
      expect(parseClock('0', '0', '1..2'), isNull);
    },
  );
  test('Video title, extension, short edge and new badge match the file', () {
    expect(movie.title, 'Another.sunset');
    expect(movie.extension, 'MP4');
    expect(movie.resolution, '1080p');
    expect(other.resolution, '1080p');
    expect(silent.resolution, '4K');
    final date = DateTime.fromMillisecondsSinceEpoch(100);
    expect(movie.recentlyAdded(date), isTrue);
    expect(movie.recentlyAdded(date.add(const Duration(days: 7))), isFalse);
    expect(
      movie.recentlyAdded(date.subtract(const Duration(milliseconds: 1))),
      isFalse,
    );
    const noExt = LocalVideo(
      id: 'unknown',
      name: 'Video',
      addedMs: 0,
      durationMs: 0,
    );
    expect(noExt.extension, isEmpty);
    expect(noExt.title, 'Video');
    expect(noExt.resolution, isEmpty);
    expect(noExt.recentlyAdded(date), isFalse);
  });

  test(
    'Stable ordering, extension search, and the most recent unfinished item',
    () {
      const done = WatchPoint(
        positionMs: 50000,
        durationMs: 32000,
        watchedMs: 300,
        completed: true,
      );
      final state = LibraryState(
        view: LibraryView.grid,
        order: LibraryOrder.recent,
        items: const [movie, other, silent],
        history: {movie.id: point, other.id: done},
      );
      expect(state.visible, [other, silent, movie]);
      expect(state.copy(order: LibraryOrder.title).visible, [
        movie,
        other,
        silent,
      ]);
      expect(state.copy(order: LibraryOrder.duration).visible, [
        movie,
        other,
        silent,
      ]);
      expect(state.copy(order: LibraryOrder.lastPlayed).visible, [
        other,
        movie,
        silent,
      ]);
      expect(state.copy(query: '   .MKV  ').visible, [silent]);
      expect(state.copy(query: 'MOV').resume, isNull);
      expect(state.resume, movie);
      expect(state.copy(items: [other]).resume, isNull);
      expect(done.fraction, 1);
      expect(done.resumeMs(80000), 0);
      expect(point.fraction, closeTo(5600 / 45000, .00001));
      expect(point.resumeMs(5600), 0);
      expect(point.resumeMs(0), 5600);
    },
  );

  test(
    'The playing queue and progress are snapshots independent of rescan',
    () {
      final rows = [movie, other];
      final watched = {movie.id: point};
      final queue = VideoQueue(rows, 1, watched);
      rows.clear();
      watched.clear();
      expect(queue.items, [movie, other]);
      expect(queue.history[movie.id], point);
      expect(() => queue.items.clear(), throwsUnsupportedError);
      expect(() => VideoQueue([], 0, {}), throwsRangeError);
    },
  );

  test(
    'Queue ends, manual moves, one-item lists and wrap-around are distinct',
    () {
      expect(nextAtEnd(1, 3, QueueRepeat.off), 2);
      expect(nextAtEnd(2, 3, QueueRepeat.off), isNull);
      expect(nextAtEnd(2, 3, QueueRepeat.all), 0);
      expect(nextAtEnd(1, 3, QueueRepeat.single), 1);
      expect(neighborIndex(1, -1, 3, QueueRepeat.single), 0);
      expect(neighborIndex(0, -1, 3, QueueRepeat.all), 2);
      expect(neighborIndex(0, -1, 1, QueueRepeat.all), 0);
      expect(neighborIndex(0, 1, 0, QueueRepeat.all), isNull);
    },
  );

  test('A–B range validates safely and clamps to an exclusive end', () {
    const section = RepeatSection(1200, 1700);
    expect(section.validFor(1700), isTrue);
    expect(section.validFor(1699), isFalse);
    expect(const RepeatSection(10, 509).validFor(1000), isFalse);
    expect(const RepeatSection(-1, 1210).validFor(1300), isFalse);
    expect(section.contains(1200), isTrue);
    expect(section.contains(1700), isFalse);
    expect(section.clamp(9000), 1699);
    expect(section.clamp(0), 1200);
  });

  test('Swipes scale with short clips, cap long jumps and honor A–B', () {
    int move(int length, double fraction, {RepeatSection? range}) =>
        swipePosition(
          startMs: 5000,
          durationMs: length,
          fraction: fraction,
          section: range,
        );
    expect(move(10000, .25), 7500);
    expect(move(10000, -.25), 2500);
    expect(move(10000, -1), 0);
    expect(move(5400000, .5), 65000);
    expect(move(5400000, 1, range: const RepeatSection(4000, 9000)), 8999);
    expect(move(0, .4), 5000);
    expect(move(10, double.nan), 5000);
  });

  test(
    'Clock labels format long videos, subsecond marks and playback speed',
    () {
      expect(watchTimeLabel(0), '00:00');
      expect(watchTimeLabel(5), '00:00.005');
      expect(watchTimeLabel(730), '00:00.73');
      expect(watchTimeLabel(1480), '00:01');
      expect(timeLabel(-20), '00:00');
      expect(timeLabel(3400, tenths: true), '00:03.4');
      expect(timeLabel(3600000), '1:00:00');
      expect(timeLabel(42017230), '11:40:17');
      expect(speedLabel(1), '1×');
      expect(speedLabel(1.5), '1.5×');
      expect(speedLabel(1.25), '1.25×');
    },
  );

  test(
    'Contain and fill keep aspect, pan is bounded and pinching keeps focus',
    () {
      const viewport = Size(320, 640);
      final video = ViewTransform.sizeOfVideo(viewport, 2, false);
      expect(video, const Size(320, 160));
      expect(
        ViewTransform.sizeOfVideo(viewport, 2, true),
        const Size(1280, 640),
      );
      expect(ViewTransform.sizeOfVideo(viewport, 0, false), viewport);
      final initial = const ViewTransform().zoom(
        start: const Offset(80, 320),
        focal: const Offset(80, 320),
        factor: 2,
        viewport: viewport,
        picture: video,
      );
      expect(initial.offset, const Offset(80, 0));
      final result = initial.zoom(
        start: Offset.zero,
        focal: const Offset(5000, 5000),
        factor: 99,
        viewport: viewport,
        picture: video,
      );
      expect(result.scale, 5);
      expect(result.offset, const Offset(640, 80));
      final smaller = result.zoom(
        start: Offset.zero,
        focal: Offset.zero,
        factor: .01,
        viewport: viewport,
        picture: video,
      );
      expect(smaller.scale, 1);
      expect(smaller.offset, Offset.zero);
    },
  );
}
