import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Real local formats, rapid switching, end modes, invalid and private files',
    (t) async {
      final j = Journey(t);
      await j.launch();
      await j.sorted();
      final library = j.bloc.library;
      final sample = j.item('Island from Above');
      final source = await library.resolve(sample);
      expect(source, isNotNull);
      final sourceFile = File(source!);
      final sourceStamp = await sourceFile.stat();
      final storage = await getApplicationDocumentsDirectory();
      final movies = await Directory(
        '${storage.path}/Movies',
      ).create(recursive: true);
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final bad = File('${movies.path}/00 QA broken $suffix.mp4');
      final copy = File('${movies.path}/01 QA imported $suffix.mp4');
      // Exclusive creation and exact-file cleanup keep pre-existing media intact.
      await bad.create(exclusive: true);
      addTearDown(() async {
        if (await bad.exists()) await bad.delete();
      });
      await bad.writeAsBytes([0, 0, 0, 24, 102, 116, 121, 112, 0, 1, 2, 3]);
      await copy.create(exclusive: true);
      addTearDown(() async {
        if (await copy.exists()) await copy.delete();
        await library.release(source);
      });
      await sourceFile.openRead().pipe(copy.openWrite());
      await j.bloc.refresh();
      await j.wait(380);
      final damaged = j.state.visible.firstWhere((v) => v.path == bad.path);
      final privateCopy = j.state.visible.firstWhere(
        (v) => v.path == copy.path,
      );
      expect(privateCopy.durationMs, closeTo(38000, 200));
      expect(privateCopy.bytes, sourceStamp.size);
      final photo = await library.thumbnail(privateCopy);
      expect(photo, isNotEmpty);
      await j.tap(j.tile(damaged), scroll: true);
      await j.until(
        () => j.onPlayer && j.player.failed,
        'safe rejection of damaged input',
        seconds: 32,
      );
      await j.wait(260);
      expect(find.text('Can’t play this video'), findsOneWidget);
      final p = j.player;
      var peak = p.feed.value.playerCount;
      void observePool() {
        final count = p.feed.value.playerCount;
        if (count > peak) peak = count;
      }

      p.feed.addListener(observePool);
      expect(p.frame.isPlaying, isFalse);
      await j.control('next');
      await j.playing(privateCopy.title);
      expect(p.frame.usedAlternative, isFalse);
      expect(p.frame.playerCount, 1);
      j.step(
        'Damaged item safely rejected. Next opened an original private copy',
      );

      int index(String name) =>
          p.queue.items.indexWhere((v) => v.title == name);
      for (final name in [
        'Canyon at Noon',
        'Ocean Study 02',
        'The Mountain Lake',
        'Wildflower Walk',
      ]) {
        await p.open(index(name), fromStart: true);
        await j.playing(name);
        final frames = p.frame.renderedFrames;
        await j.until(
          () => p.frame.renderedFrames > frames + 5,
          'additional rendered frames for $name',
        );
        expect(p.frame.playerCount, 1);
        if (name == 'Wildflower Walk') {
          expect(p.frame.aspectRatio, lessThan(1));
          expect(p.frame.audioSelected, isFalse);
          await j.tool('Background audio');
          expect(p.feed.backgroundAudioEnabled, isFalse);
        }
        j.step(
          '$name ${p.frame.width}×${p.frame.height} decoder=${p.frame.decoder} '
          'alternative=${p.frame.usedAlternative}',
        );
      }

      final island = index(sample.title);
      await p.open(island, fromStart: true);
      await j.playing(sample.title);
      for (var i = 0; i < 9; i++) {
        await j.tap(j.key('next'), ms: 25);
        await j.tap(j.key('previous'), ms: 25);
      }
      await j.playing(sample.title);
      expect(p.index, island);
      expect(p.feed.videos.length, lessThanOrEqualTo(3));
      expect(p.frame.playerCount, 1);
      expect(p.frame.id, sample.id);
      j.step('18 rapid next/previous taps ended on one correct output');

      await p.open(index('Milo in the Garden'), fromStart: true);
      await j.playing('Milo in the Garden');
      final original = p.generation;
      p.setRepeat(QueueRepeat.single);
      p.seek(p.durationMs - 800);
      await j.until(
        () => p.frame.position.inMilliseconds > p.durationMs - 1150,
        'end of single clip',
      );
      await j.until(
        () => p.frame.position.inMilliseconds < 1400 && p.frame.isPlaying,
        'repeat one wrap',
      );
      expect(p.generation, original);
      expect(p.video.title, 'Milo in the Garden');
      p.setRepeat(QueueRepeat.off);
      final nextTitle = p.queue.items[p.index + 1].title;
      p.seek(p.durationMs - 1100);
      await j.playing(nextTitle);
      expect(p.generation, original + 1);
      await p.open(p.count - 1, fromStart: true);
      await j.playing(p.video.title);
      p.seek(p.durationMs - 950);
      await j.until(() => p.ended, 'last video ends');
      expect(p.next, isNull);
      p.setRepeat(QueueRepeat.all);
      expect(p.next, 0);
      p.replay();
      await j.playing(p.video.title);
      p.seek(p.durationMs - 1100);
      await j.until(
        () => p.index == 0 && p.failed,
        'repeat all wraps to the first damaged entry',
        seconds: 30,
      );
      await j.control('next');
      await j.playing(privateCopy.title);
      p.setRepeat(QueueRepeat.off);
      p.feed.removeListener(observePool);
      expect(peak, 1, reason: 'Movie mode must never prewarm a second player');
      await j.back();
      expect(j.state.history.containsKey(damaged.id), isFalse);
      j.step('Single loop, advance, end of list and full wrap verified');
      await j.tap(j.key('options-${privateCopy.id}'), scroll: true);
      await j.label('Remove imported copy');
      await j.label('Remove');
      await j.until(
        () =>
            !j.state.busy && !j.state.items.any((v) => v.id == privateCopy.id),
        'remove only the private copy',
      );
      expect(await copy.exists(), isFalse);
      final after = await sourceFile.stat();
      expect(after.size, sourceStamp.size);
      expect(after.modified, sourceStamp.modified);
      j.step('Private copy removed, original unchanged');
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
