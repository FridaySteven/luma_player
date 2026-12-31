import 'package:feed_video_compat/feed_video_compat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/app/di/service_locator.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/widgets/video_tiles.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';

import 'support/journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Local collection, controls, queue, stop, resume and clear',
    (tester) async {
      final j = Journey(tester);
      await j.launch();
      await j.tip('Grid view');
      expect(j.state.view, LibraryView.grid);
      expect(
        tester.widget<VideoTile>(find.byType(VideoTile).first).grid,
        isTrue,
      );
      await j.tip('Add videos');
      expect(find.text('Import from Files'), findsOneWidget);
      await j.tip('Close');
      await j.tip('Search videos');
      await tester.enterText(find.byType(TextField), 'Nothing-with-this-name');
      await j.until(
        () =>
            j.state.visible.isEmpty &&
            find.text('No videos found').evaluate().isNotEmpty,
        'empty query and matching UI',
      );
      expect(find.text('No videos found'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'isLAND');
      await j.until(() => j.state.visible.length == 1, 'one search hit');
      expect(j.state.visible.single.title, 'Island from Above');
      await j.tip('Cancel');
      await j.sorted();
      final video = j.item('Island from Above');
      final size = j.state.visible.length;
      await j.tap(j.key('options-${video.id}'), scroll: true);
      await j.label('Video details');
      expect(
        find.text('720 × 1280').evaluate().isNotEmpty ||
            find.text('1280 × 720').evaluate().isNotEmpty,
        isTrue,
      );
      await j.tip('Close');
      j.step('Library layout, search, sort and metadata verified');
      await j.open(video.title);
      final p = j.player;
      expect(p.count, size);
      expect(p.frame.usedAlternative, isFalse);
      expect(p.frame.audioSelected, isTrue);
      final first = p.frame.renderedFrames;
      await j.until(
        () => p.frame.renderedFrames > first + 3 && p.positionMs > 300,
        'advancing frames',
      );
      await j.paused();
      final stoppedAt = p.positionMs;
      await j.wait(450);
      expect(p.positionMs, closeTo(stoppedAt, 160));
      await j.control('bottom-play');
      await j.until(() => p.frame.isPlaying, 'bottom play');
      await j.control('bottom-play');
      await j.paused();

      await j.control('mute');
      expect(p.feed.muted, isTrue);
      await j.control('mute');
      expect(p.feed.muted, isFalse);
      await j.control('more', ms: 460);
      final slider = tester.getRect(find.byType(Slider));
      await tester.tapAt(slider.center);
      await j.wait(250);
      expect(p.feed.volume, closeTo(.5, .08));
      await j.tip('Close');
      await j.control('speed', ms: 480);
      await j.label('1.5×');
      expect(p.feed.speed, 1.5);
      await j.control('repeat', ms: 480);
      await j.label('Repeat one');
      expect(p.repeat, QueueRepeat.single);
      expect(p.feed.loop, isTrue);
      await j.control('repeat', ms: 480);
      await j.label('Repeat all');
      expect(p.repeat, QueueRepeat.all);
      expect(p.feed.loop, isFalse);
      await j.control('repeat', ms: 480);
      await j.label('Play list once');
      expect(p.repeat, QueueRepeat.off);
      await j.tool('Gesture guide');
      expect(
        find.textContaining('Slide down to lock or unlock'),
        findsOneWidget,
      );
      await j.label('Done');
      await j.tool('Audio & subtitles');
      expect(find.text('Audio track'), findsOneWidget);
      expect(find.text('No embedded text subtitles'), findsOneWidget);
      await j.tip('Close');
      final adapter = p.feed.compatibility! as LocalVideoCompatibility;
      final software = p.preferences.allowSoftwareVideo;
      final picture = p.frame;
      addTearDown(() => p.preferences.setSoftwareVideo(software));
      for (final allowed in [!software, software]) {
        await j.tool('Software video fallback');
        expect(p.preferences.allowSoftwareVideo, allowed);
        expect(adapter.allowSoftwareVideo, allowed);
        expect(p.frame.usedAlternative, isFalse);
        expect(p.frame.attempts, 1);
        expect(p.frame.textureId, picture.textureId);
        expect(p.frame.decoder, picture.decoder);
        expect(p.frame.position, picture.position);
        expect(p.frame.isPlaying, isFalse);
      }
      j.step(
        'Transport, repeat, volume, speed, guide, tracks and fallback verified',
      );

      await j.show();
      final rail = tester.getRect(j.key('seek-rail'));
      await tester.tapAt(rail.center);
      await j.at(p.durationMs ~/ 2);
      final drag = await tester.startGesture(rail.center);
      await drag.moveBy(Offset(rail.width * .08, 0));
      await j.wait(120);
      await drag.moveTo(
        Offset(rail.left + 8 + (rail.width - 16) * .7, rail.center.dy),
      );
      await drag.up();
      await j.at((p.durationMs * .7).round());
      await j.tool('Stop');
      expect(p.stopped, isTrue);
      expect(p.positionMs, 0);
      expect(p.intended, isFalse);
      await j.control('center-play');
      await j.playing(video.title);
      expect(p.positionMs, lessThan(4000));
      final next = p.queue.items[p.index + 1];
      await j.control('next');
      await j.playing(next.title);
      await j.control('previous');
      await j.playing(video.title);
      expect(p.feed.videos.length, lessThanOrEqualTo(3));

      await j.paused();
      await j.tool('Play queue');
      final high = find.descendant(
        of: find.byType(ListTile),
        matching: find.text('High Tide'),
      );
      await j.tap(high, scroll: true, ms: 500);
      await j.playing('High Tide');
      await j.paused();
      await j.seek(16400);
      final activeId = p.video.id;
      await j.back();
      await j.until(() => j.state.resume?.id == activeId, 'latest card');
      expect(j.state.history[activeId]!.positionMs, closeTo(16400, 500));
      final database = await getIt<ViewingHistory>().read();
      expect(database[activeId]!.positionMs, closeTo(16400, 500));
      await j.tap(find.byType(ContinueCard), scroll: true);
      await j.playing('High Tide');
      expect(j.player.resumedAt, closeTo(16400, 500));
      expect(
        j.player.frame.position.inMilliseconds,
        inInclusiveRange(15700, 19800),
      );
      await j.paused();
      await j.back();
      await j.tap(j.key('options-$activeId'), scroll: true);
      await j.label('Clear watch progress');
      await j.until(
        () => !j.state.history.containsKey(activeId),
        'progress reset',
      );
      expect(
        (await getIt<ViewingHistory>().read()).containsKey(activeId),
        isFalse,
      );
      j.step('Timeline, queue, stop, persisted resume and reset verified');
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
