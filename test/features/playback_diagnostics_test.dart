import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/app/localization/generated/app_localizations.dart';
import 'package:luma_player/app/theme/app_theme.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/player/data/recording_headers.dart';
import 'package:luma_player/features/player/presentation/player_session.dart';
import 'package:luma_player/features/player/presentation/widgets/playback_diagnostics_sheet.dart';
import 'package:luma_player/features/player/presentation/widgets/player_tools.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'reports a missed resume and blocked actions without names or source paths',
    () async {
      final history = MemoryHistory()..records[movie.id] = point;
      final feed = TestFeed(collectDiagnostics: true);
      final p = session(feed: feed, history: history);
      addTearDown(p.dispose);
      await p.start();
      feed.report(0, seekable: false);
      final trace = p.diagnostics!;
      trace.action(PlaybackAction.swipe);
      for (var i = 0; i < 100; i++) {
        trace.action(PlaybackAction.timeline);
      }
      feed.report(500, seekable: false);
      final summary = trace.snapshot(await trace.headers());
      expect(summary, contains('blocked=nativeUnseekable'));
      expect(summary, contains('swipe allowed=false'));
      expect(summary, contains('requestedMs=5600'));
      expect(summary, contains('firstFrameMs=0 missedMs=5600'));
      expect(summary, contains('bookmarkMs=5600'));
      expect(summary, contains('canSeek=false canMark=false'));
      expect(summary, contains('native=no snapshot'));
      for (final privateText in [
        movie.name,
        movie.title,
        movie.id,
        '/media/',
      ]) {
        expect(summary, isNot(contains(privateText)));
      }
      expect('timeline allowed=false'.allMatches(summary), hasLength(1));
      await p.open(1);
      feed.report(900);
      expect(trace.current, isFalse);
      expect(trace.snapshot(''), 'Playback selection changed');
      final next = p.diagnostics!.snapshot('');
      expect(next, isNot(contains('requestedMs=5600')));
      expect(next, isNot(contains('timeline allowed=false')));
    },
  );

  test(
    'seek history is bounded, with targets separated from the native clock',
    () async {
      final feed = TestFeed(collectDiagnostics: true);
      final p = session(feed: feed);
      addTearDown(p.dispose);
      await p.start();
      feed.report(300);
      for (var i = 1; i <= 80; i++) {
        p.seek(i * 500);
        feed.report(i * 500);
      }
      p.seek(42000);
      final pending = p.diagnostics!.snapshot('test');
      expect(pending, contains('clockMs=40000 uiMs=42000 pendingMs=42000'));
      expect(pending, contains('target=42000'));
      expect(
        pending.split('\n').where((s) => s.startsWith('+')).length,
        lessThanOrEqualTo(14),
      );
      feed.report(42006);
      expect(p.diagnostics!.snapshot('test'), contains('actual=42006'));
    },
  );

  test(
    'header scan is read only, bounded and never prints arbitrary atom data',
    () async {
      final temp = await Directory.systemTemp.createTemp('luma-report-');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/private-video-name.mp4');
      List<int> box(String type, List<int> data) {
        final n = ByteData(4)..setUint32(0, 8 + data.length);
        return [...n.buffer.asUint8List(), ...type.codeUnits, ...data];
      }

      const text = 'Personal data goes here';
      final input = [
        ...box('ftyp', 'isom'.codeUnits),
        ...box('moov', box('trak', box('stss', [0, 0, 0, 0, 0, 0, 0, 7]))),
        ...box('SECR', text.codeUnits),
        ...box('mdat', text.codeUnits),
      ];
      await file.writeAsBytes(input);
      final headers = await inspectRecordingHeaders(file.path);
      expect(headers, contains('moov:1'));
      expect(headers, contains('stss=7'));
      for (final value in ['SECR', text, 'private-video-name', temp.path]) {
        expect(headers, isNot(contains(value)));
      }
      expect(await file.readAsBytes(), input);
      await file.writeAsBytes([
        for (var i = 0; i < 1500; i++) ...box('free', []),
      ]);
      expect(await inspectRecordingHeaders(file.path), startsWith('partial'));
      await file.writeAsBytes([0, 0, 0, 64, ...'ftyp'.codeUnits]);
      expect(await inspectRecordingHeaders(file.path), startsWith('badSize@0'));
    },
  );

  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.dark(),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );

  testWidgets('sessions with diagnostics disabled omit the report menu item', (
    t,
  ) async {
    final feed = TestFeed();
    final p = session(feed: feed);
    addTearDown(p.dispose);
    await p.start();
    feed.report(500);
    expect(p.diagnostics, isNull);
    await t.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                playbackTools(context, p, lockedDirection: false, fill: false),
            child: const Text('Controls'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Controls'));
    await t.pumpAndSettle();
    expect(find.text('Playback diagnostics'), findsNothing);
  });

  testWidgets(
    'copy matches visible failure, survives clipboard denial and never auto-copies',
    (t) async {
      PackageInfo.setMockInitialValues(
        appName: 'Luma',
        packageName: 'private.package',
        version: '2.3.4',
        buildNumber: '56',
        buildSignature: 'private-signature',
      );
      final library = MemoryLibrary()
        ..errors[movie.id] = MediaProblem.permission;
      final p = session(
        library: library,
        feed: TestFeed(collectDiagnostics: true),
      );
      addTearDown(p.dispose);
      addTearDown(library.changed.close);
      await p.start();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var failWrite = true;
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (failWrite) throw PlatformException(code: 'denied');
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 568);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlaybackDiagnostics(context, p.diagnostics!),
              child: const Text('Report'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Report'));
      await t.pumpAndSettle();
      final report = t
          .widget<SelectableText>(find.byKey(const Key('playback-report-text')))
          .data!;
      expect(report, startsWith('Luma 2.3.4+56 | playback report v1'));
      expect(report, isNot(contains('private.package')));
      expect(report, isNot(contains('private-signature')));
      expect(report, contains('sourceError=permission'));
      expect(copied, isNull);
      await t.tap(find.text('Copy report'));
      await t.pumpAndSettle();
      expect(find.textContaining('Couldn’t copy'), findsOneWidget);
      expect(copied, isNull);
      failWrite = false;
      await t.tap(find.text('Copy report'));
      await t.pumpAndSettle();
      expect(find.text('Report copied'), findsOneWidget);
      expect(copied, report);
      t.view.physicalSize = const Size(568, 320);
      await t.pumpAndSettle();
      expect(find.text('Report copied').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
