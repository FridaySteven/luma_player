import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/app/di/service_locator.dart';
import 'package:luma_player/app/router/app_router.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const lab = String.fromEnvironment('LUMA_STARTUP');
  if (lab.isEmpty) return;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'Original 720p movie starts at zero and at saved positions',
    (tester) async {
      expect(lab, matches(RegExp(r'^luma-lab-[0-9a-f]{32}$')));
      final j = Journey(tester);
      await j.launch();
      final root = await getApplicationDocumentsDirectory();
      final staged = Directory(path.join(root.path, lab));
      final movies = await Directory(path.join(root.path, 'Movies')).create();
      const name = '$lab.mp4';
      final target = path.join(movies.path, name);
      expect(
        await FileSystemEntity.type(target, followLinks: false),
        FileSystemEntityType.notFound,
      );
      final file = await File(
        path.join(staged.path, 'bench-startup.mp4'),
      ).rename(target);
      const id = 'doc:$name';
      addTearDown(() async {
        await getIt<ViewingHistory>().forget(id);
        await file.delete();
        await staged.delete();
      });
      final video = LocalVideo(
        id: id,
        name: name,
        addedMs: 0,
        durationMs: 7326000,
        width: 1280,
        height: 720,
        path: file.path,
      );
      final library = getIt<VideoLibrary>();
      final router = getIt<AppRouter>();
      final starts = <int>[];
      final resumes = <int>[];
      // Simulate opening from a list tile. Reload the Flutter thumbnail
      // each time and exclude the first route from both medians to limit
      // JIT warm-up effects. OS file caches may stay warm.
      for (var i = -1; i < 14; i++) {
        library.clearThumbnails();
        final tile = await library.thumbnail(video);
        expect(tile, isNotNull);
        final position = i < 0 || i.isEven ? 0 : 3723500 + (i ~/ 2) * 240000;
        final queue = VideoQueue(
          [video],
          0,
          {
            if (position > 0)
              id: WatchPoint(
                positionMs: position,
                durationMs: video.durationMs,
                watchedMs: 1,
              ),
          },
        );
        final elapsed = Stopwatch()..start();
        unawaited(router.push<void>(PlayerRoute(queue: queue)));
        await tester.pump();
        while (!j.onPlayer) {
          if (elapsed.elapsed.inSeconds > 5) fail('Player route did not open');
          await tester.pump(const Duration(milliseconds: 8));
        }
        final p = j.player;
        int? firstPosition;
        void sample() {
          if (p.frame.hasFrame) {
            firstPosition ??= p.frame.position.inMilliseconds;
          }
        }

        p.addListener(sample);
        sample();
        while (firstPosition == null ||
            find.byType(Texture).evaluate().isEmpty) {
          if (p.failed || elapsed.elapsed.inSeconds > 12) {
            fail('No texture at $position, ${p.problem} ${p.frame.failure}');
          }
          await tester.pump(const Duration(milliseconds: 8));
        }
        final textureMs = elapsed.elapsedMilliseconds;
        p.removeListener(sample);
        expect(firstPosition, inInclusiveRange(position - 150, position + 350));
        final firstMs = p.frame.firstFrame!.inMilliseconds;
        await j.until(
          () =>
              p.frame.isPlaying &&
              p.frame.renderedFrames >= 2 &&
              p.frame.position.inMilliseconds > position,
          'advancing original',
        );
        expect(p.frame.usedAlternative, isFalse);
        expect(p.frame.id, id);
        expect(p.frame.playerCount, 1);
        expect(
          library.cachedThumbnail(video),
          same(tile),
          reason: 'Opening must not replace the existing tile with a new still',
        );
        expect(p.frame.attempts, 1);
        expect(p.frame.width, 1280);
        expect(p.durationMs, closeTo(video.durationMs, 100));
        expect(p.resumedAt, position);
        j.step(
          'STARTUP trial=$i target=$position first=$firstPosition native=$firstMs texture=$textureMs',
        );
        if (i >= 0) (position == 0 ? starts : resumes).add(firstMs);
        await j.back();
      }
      starts.sort();
      resumes.sort();
      j.step(
        'STARTUP native medians start=${starts[3]} resume=${resumes[3]} ms',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
