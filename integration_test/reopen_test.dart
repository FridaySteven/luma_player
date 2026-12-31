import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/app/di/service_locator.dart';
import 'package:luma_player/features/library/data/device_library.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/library/presentation/widgets/video_tiles.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const lab = String.fromEnvironment('LUMA_TRACKS');
  const phase = String.fromEnvironment('LUMA_PHASE');
  const longVideo = bool.fromEnvironment('LUMA_LONG');
  const savedMs = longVideo ? 3723500 : 6200;
  const savedMode = longVideo ? QueueRepeat.all : QueueRepeat.single;
  const sourceName = longVideo ? 'bench-long.mp4' : 'bench-tracks.mp4';
  if (lab.isEmpty) return;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'Private video $sourceName across launches ($phase)',
    (t) async {
      expect(lab, matches(RegExp(r'^luma-lab-[0-9a-f]{32}$')));
      expect(phase, anyOf('save', 'reopen'));
      const title = '00 $lab';
      const name = '$title.mp4';
      const id = 'doc:$name';
      final root = await getApplicationDocumentsDirectory();
      final copy = File(path.join(root.path, 'Movies', name));
      final j = Journey(t);
      var keep = false;
      if (phase == 'save') {
        expect(
          await FileSystemEntity.type(copy.path, followLinks: false),
          FileSystemEntityType.notFound,
        );
        final staging = Directory(path.join(root.path, lab));
        final source = await File(
          path.join(staging.path, sourceName),
        ).rename(path.join(staging.path, name));
        final original = await source.readAsBytes();
        // Supply the on-disk picker result, then run the production copy path.
        final importer = DeviceLibrary(
          picker: () async => [XFile(source.path)],
        );
        try {
          expect(await importer.importVideos(), 1);
          expect(await source.readAsBytes(), original);
          expect(await copy.readAsBytes(), original);
        } finally {
          await importer.close();
          await source.delete();
          await staging.delete();
        }
      }
      addTearDown(() async {
        if (keep) return;
        if (await copy.exists()) await copy.delete();
        if (getIt.isRegistered<ViewingHistory>()) {
          await getIt<ViewingHistory>().forget(id);
        }
      });

      await j.launch();
      expect(j.item(title).imported, isTrue);
      if (phase == 'save') {
        await j.sorted();
        await j.open(title);
        await j.paused();
        if (longVideo) {
          await _checkLongTimeline(j, savedMs);
        } else {
          await _checkTracks(j);
          await j.seek(savedMs);
        }
        await j.control('repeat', ms: 480);
        await j.label(longVideo ? 'Repeat all' : 'Repeat one');
        if (!j.player.feed.muted) await j.control('mute');
        expect(j.player.repeat, savedMode);
        expect(j.player.feed.muted, isTrue);
        await j.back();
        await j.until(() => j.state.resume?.id == id, 'persisted item');
        await j.tip('Grid view');
        expect(j.state.view, LibraryView.grid);
        expect(j.state.history[id]!.positionMs, closeTo(savedMs, 500));
        j.step(
          'Private import, grid, title order and ${savedMs}ms playback position saved',
        );
        keep = true;
      } else {
        expect(j.state.view, LibraryView.grid);
        expect(j.state.order, LibraryOrder.title);
        expect(j.state.resume?.id, id);
        final settings = getIt<PlaybackPreferences>();
        expect(settings.muted, isTrue);
        expect(settings.repeat, savedMode);
        await j.tap(find.byType(ContinueCard), scroll: true);
        await j.playing(title);
        expect(j.player.resumedAt, closeTo(savedMs, 500));
        expect(j.key('player-feedback'), findsNothing);
        expect(
          j.player.frame.position.inMilliseconds,
          inInclusiveRange(savedMs - 600, savedMs + 2550),
        );
        expect(j.player.feed.caption.value, isEmpty);
        expect(j.player.feed.muted, isTrue);
        expect(j.player.repeat, savedMode);
        expect(j.player.feed.loop, !longVideo);
        await j.paused();
        j.step('Cold start restored mute and ${savedMode.name} mode');
        // Disabling both must stick as well. Use the other speaker button.
        await j.control('more', ms: 510);
        await j.tip('Unmute');
        await j.tip('Close');
        await j.control('repeat', ms: 480);
        await j.label('Play list once');
        expect(settings.muted, isFalse);
        expect(settings.repeat, QueueRepeat.off);
        await j.back();
        await j.tap(j.key('options-$id'), scroll: true);
        await j.label('Remove imported copy');
        await j.label('Remove');
        await j.until(
          () => !j.state.busy && !j.state.items.any((v) => v.id == id),
          'import removed',
        );
        expect(await copy.exists(), isFalse);
        expect((await getIt<ViewingHistory>().read()).containsKey(id), isFalse);
        await j.sorted();
        // Extra recordings can put the reference tile outside the lazy
        // list's build range after the imported video disappears.
        final reference = j.tile(j.item('Island from Above'));
        if (reference.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            reference,
            260,
            scrollable: find.byType(Scrollable).first,
          );
          await j.wait(240);
        }
        await j.open('Island from Above');
        expect(j.player.feed.muted, isFalse);
        expect(j.player.repeat, QueueRepeat.off);
        await j.back();
        j.step(
          'Cold start restored layout, sorting and position. Different video opened unmuted in play-list-once mode',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

Future<void> _checkTracks(Journey j) async {
  final p = j.player;
  final tracks = await p.feed.getTracks();
  p.feed.caption.addListener(
    () => j.step('Cue at ${p.positionMs} ms = [${p.feed.caption.value}]'),
  );
  expect(tracks.audio, hasLength(2));
  expect(tracks.subtitles, hasLength(2));

  await j.tool('Audio & subtitles');
  await j.tap(find.text(tracks.audio.last.label).first, scroll: true, ms: 640);
  final audio = (await p.feed.getTracks()).audio.singleWhere((a) => a.selected);
  expect(audio.language, 'es');
  await j.tool('Audio & subtitles');
  await j.tap(
    find.text(tracks.subtitles.last.label).last,
    scroll: true,
    ms: 570,
  );
  final selected = (await p.feed.getTracks()).subtitles.singleWhere(
    (s) => s.selected,
  );
  j.step(
    'Selected ${selected.label} ${selected.language} at ${p.positionMs} ms',
  );
  expect(selected.language, 'es');
  await j.seek(600);
  await j.control('center-play');
  await j.until(
    () => find.text('Segundo').evaluate().isNotEmpty,
    'Spanish text in Flutter',
  );
  await j.paused();
  await j.tool('Audio & subtitles');
  await j.tap(
    find.text(tracks.subtitles.first.label).last,
    scroll: true,
    ms: 570,
  );
  await j.seek(5500);
  await j.control('center-play');
  await j.until(
    () => find.text('First 2').evaluate().isNotEmpty,
    'English text in Flutter',
  );
  await j.paused();
  await j.tool('Audio & subtitles');
  await j.label('Off');
  expect(p.feed.caption.value, isEmpty);
  expect(find.text('First 2'), findsNothing);
  j.step(
    'Second audio track, Spanish and English captions, captions off verified',
  );
}

Future<void> _checkLongTimeline(Journey j, int savedMs) async {
  final p = j.player;
  expect(p.frame.usedAlternative, isFalse);
  expect(p.canSeek, isTrue);
  expect(p.durationMs, closeTo(7326000, 100));
  expect(find.text('2:02:06'), findsWidgets);
  await j.seek(7320000);
  // A long movie still permits fine local navigation. Four quick seeks here
  // must finish at the last target even if a decoder is catching up.
  for (final ms in [103000, 5800500, 12750, 3772000]) {
    p.seek(ms);
  }
  await j.at(3772000);
  expect(p.intended, isFalse);
  await j.control('jump-to-time', ms: 500);
  for (final field in const {
    'hours': '1',
    'minutes': '2',
    'seconds': '3.5',
  }.entries) {
    final input = j.key('time-${field.key}');
    await j.tap(input, ms: 250, scroll: true);
    final editor = j.tester.widget<EditableText>(
      find.descendant(of: input, matching: find.byType(EditableText)),
    );
    final value = editor.controller.value;
    expect(value.selection.textInside(value.text), value.text);
    await j.tester.enterText(input, field.value);
    await j.wait(140);
  }
  await j.tap(j.key('time-apply'), scroll: true, ms: 600);
  await j.at(savedMs, tolerance: 175);
  expect(find.text('1:02:03'), findsWidgets);
  expect(p.intended, isFalse);
  j.step(
    'Original 2:02:06 movie, last seek wins and 1:02:03.500 time entry verified',
  );
}
