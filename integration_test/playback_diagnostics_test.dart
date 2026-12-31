import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luma_player/core/widgets/app_button.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/main.dart' as app;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'support/journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'The report matches the clipboard for linear, seekable and failed videos',
    (t) async {
      final j = Journey(t);
      final folder = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/Movies',
      );
      await folder.create(recursive: true);
      final broken = File(
        '${folder.path}/Corrupt-QA-${DateTime.now().microsecondsSinceEpoch}.mp4',
      );
      await broken.create(exclusive: true);
      addTearDown(() async {
        if (await broken.exists()) await broken.delete();
      });
      await broken.writeAsBytes([0, 0, 0, 24, 102, 116, 121, 112, 0, 1, 2, 3]);
      await app.main();
      await t.pump();
      await j.until(
        () => j.onLibrary && !j.state.busy && j.state.access.readable,
        'seeded library',
      );
      await j.sorted();
      LocalVideo title(String name) => j.item(name);
      final damaged = j.state.items.singleWhere((v) => v.path == broken.path);

      Future<String> copy({bool failed = false}) async {
        if (failed) {
          await j.label('Playback diagnostics');
        } else {
          await j.tool('Playback diagnostics');
        }
        final target = j.key('copy-playback-report');
        await j.until(
          () =>
              target.evaluate().isNotEmpty &&
              t.widget<AppButton>(target).onPressed != null,
          'report collected',
        );
        final text = t
            .widget<SelectableText>(j.key('playback-report-text'))
            .data!;
        final info = await PackageInfo.fromPlatform();
        expect(text, startsWith('Luma ${info.version}+${info.buildNumber} | '));
        expect(text.length, lessThan(8000));
        for (final privateValue in [
          j.player.video.name,
          j.player.video.id,
          '/sdcard/',
          '/storage/',
          '/data/',
          'content://',
          'file://',
        ]) {
          expect(text, isNot(contains(privateValue)));
        }
        await j.tap(target);
        expect(find.text('Report copied'), findsOneWidget);
        final copied = await Clipboard.getData(Clipboard.kTextPlain);
        expect(copied?.text, text);
        j.step(
          'Clipboard and displayed report match (${text.length} characters)',
        );
        await j.tip('Refresh report');
        await j.until(
          () => t.widget<AppButton>(target).onPressed != null,
          'updated report',
        );
        await j.tip('Close');
        return text;
      }

      final linearVideo = title('NoSeek');
      if (j.state.history[linearVideo.id]?.inProgress == true) {
        // A previous failed resume intentionally protects the old bookmark.
        await j.tap(j.key('options-${linearVideo.id}'), scroll: true);
        await j.label('Play from start');
      } else {
        await j.tap(j.tile(linearVideo), scroll: true);
      }
      await j.until(
        () => j.onPlayer && j.player.ready && j.player.positionMs >= 2800,
        'linear playback',
      );
      await j.paused();
      expect(j.player.canSeek, isFalse);
      await t.tapAt(t.getCenter(j.key('seek-rail')));
      await t.timedDragFrom(
        j.point(.15, .41),
        const Offset(115, 0),
        const Duration(milliseconds: 280),
      );
      await t.tapAt(t.getCenter(j.key('mark-a')));
      await t.tapAt(t.getCenter(j.key('mark-b')));
      await j.wait(200);
      final linear = await copy();
      for (final part in [
        'index=singlePointNoInternalSync',
        'extractor=fragmentedMP4',
        'nativeSeekable=false',
        'canSeek=false canMark=false',
        'Media3Error=none',
        'moof:1',
        'swipe allowed=false',
        'timeline allowed=false',
        'markA allowed=false',
        'markB allowed=false',
      ]) {
        expect(linear, contains(part));
      }
      final saved = j.player.positionMs;
      await j.back();
      await j.tap(j.tile(title('NoSeek')), scroll: true);
      await j.until(
        () => j.onPlayer && j.player.missedResume > 0,
        'unsuccessful resume',
      );
      await j.paused();
      final resumed = await copy();
      expect(resumed, contains('requestedMs=$saved'));
      expect(resumed, contains('missedMs=$saved'));
      expect(resumed, contains('resume missed'));
      await j.back();

      for (final name in ['Rebuilt', 'Normal']) {
        await j.open(name);
        await j.paused();
        await j.seek(17250);
        await j.wait(350);
        final report = await copy();
        expect(
          report,
          contains(name == 'Rebuilt' ? 'index=rebuilt' : 'index=native'),
        );
        expect(report, contains('canSeek=true canMark=true'));
        expect(report, contains('lastSeekMs=17250'));
        expect(report, contains('target=17250'));
        expect(report, contains('frame after seek target=17250'));
        expect(report, isNot(contains('singlePointNoInternalSync')));
        await j.back();
      }
      await j.tap(j.tile(damaged), scroll: true);
      await j.until(
        () => j.onPlayer && j.player.failed,
        'damaged file rejected',
        seconds: 35,
      );
      final failure = await copy(failed: true);
      expect(failure, contains('playback failed'));
      expect(failure, contains(RegExp('Media3Error=[0-9]+')));
      expect(failure, isNot(contains('lastSeekMs=17250')));
      await j.back();
      j.step(
        'Verified blocked gestures, missed resume, rebuilt and native seek tables, and explicit playback failure',
      );
    },
    skip: !Platform.isAndroid,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
