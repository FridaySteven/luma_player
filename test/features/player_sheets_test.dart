import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/app/localization/generated/app_localizations.dart';
import 'package:luma_player/app/theme/app_theme.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:luma_player/features/player/presentation/player_session.dart';
import 'package:luma_player/features/player/presentation/widgets/playback_times.dart';
import 'package:luma_player/features/player/presentation/widgets/player_tools.dart';

import 'package:luma_player/features/player/presentation/widgets/time_entry.dart';

import '../support/fakes.dart';

void main() {
  Future<PlayerSession> setup(
    WidgetTester t,
    Future<void> Function(BuildContext, PlayerSession) open,
  ) async {
    final feed = TestFeed();
    final p = session(feed: feed);
    await p.start();
    feed.report(5800);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => open(context, p),
              child: const Text('Open tools'),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Open tools'));
    await t.pumpAndSettle();
    return p;
  }

  for (final withKeyboard in [true, false]) {
    testWidgets(
      'Invalid timer can be corrected and submitted via ${withKeyboard ? 'keyboard' : 'button'}',
      (t) async {
        final p = await setup(t, sleepTools);
        final input = find.byType(TextField);
        expect(input, findsOneWidget);
        await t.enterText(input, '0');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
        expect(find.text('Enter 1 to 720 minutes'), findsOneWidget);
        expect(p.deadline, isNull);
        await t.enterText(input, '1');
        await t.pumpAndSettle();
        expect(find.text('Enter 1 to 720 minutes'), findsNothing);
        expect(t.widget<TextField>(input).controller!.text, '1');
        if (withKeyboard) {
          await t.testTextInput.receiveAction(TextInputAction.done);
        } else {
          await t.tap(find.text('Start timer'));
        }
        await t.pumpAndSettle();
        expect(p.deadline, isNotNull);
        expect(p.secondsLeft, inInclusiveRange(58, 60));
        p.dispose();
      },
    );
  }
  testWidgets(
    'A timer expiring in the section editor must stay paused when it closes',
    (t) async {
      final p = await setup(t, (context, p) {
        p.setSleep(const Duration(seconds: 2));
        return sectionTools(context, p);
      });
      expect(p.intended, isFalse);
      await t.pump(const Duration(seconds: 3));
      expect(p.deadline, isNull);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      expect(p.intended, isFalse);
      p.dispose();
    },
  );
  testWidgets('Volume and queue rows have a Material ancestor in the sheet', (
    t,
  ) async {
    final p = await setup(t, (context, p) async {
      final action = await playbackTools(
        context,
        p,
        lockedDirection: false,
        fill: false,
      );
      if (action == PlayerTool.queue && context.mounted) {
        await queueTools(context, p);
      }
    });
    expect(find.byType(Slider), findsOneWidget);
    await t.ensureVisible(find.text('Play queue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Play queue'));
    await t.pumpAndSettle();
    expect(find.text('Beach'), findsOneWidget);
    await t.tap(find.text('Beach'));
    await t.pumpAndSettle();
    expect(p.video, other);
    expect(t.takeException(), isNull);
    p.dispose();
  });

  testWidgets(
    'Typing after the first tap replaces a time component without clearing it',
    (t) async {
      final p = await setup(t, jumpToTime);
      for (final field in ['minutes', 'seconds']) {
        final input = find.byKey(Key('time-$field'));
        await t.tap(input);
        await t.pumpAndSettle();
        final editor = t.widget<EditableText>(
          find.descendant(of: input, matching: find.byType(EditableText)),
        );
        final value = editor.controller.value;
        expect(value.text, isNotEmpty);
        expect(value.selection.textInside(value.text), value.text);
        final changed = value.replaced(
          value.selection,
          field == 'minutes' ? '0' : '12',
        );
        t.testTextInput.updateEditingValue(changed);
        await t.pumpAndSettle();
        // A later tap still lets the viewer place the caret.
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(input);
        await t.pumpAndSettle();
        expect(editor.controller.selection.isCollapsed, isTrue);
      }
      await t.tap(find.byKey(const Key('time-apply')));
      await t.pumpAndSettle();
      expect(p.positionMs, 12000);
      p.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'Manual seek only commits a valid timestamp to the current media',
    (t) async {
      final p = await setup(t, jumpToTime);
      final seconds = find.byKey(const Key('time-seconds'));
      expect(find.byKey(const Key('time-hours')), findsNothing);
      await t.enterText(seconds, '46.0');
      await t.tap(find.byKey(const Key('time-apply')));
      await t.pumpAndSettle();
      expect(find.text('Enter a time within this video'), findsOneWidget);
      expect(p.positionMs, 5800);
      await t.enterText(seconds, '12.345');
      await t.tap(find.byKey(const Key('time-apply')));
      await t.pumpAndSettle();
      expect(p.positionMs, 12345);
      expect(p.intended, isTrue);
      p.dispose();
    },
  );

  testWidgets('A stale timestamp cannot seek a replacement video', (t) async {
    final p = await setup(t, jumpToTime);
    await t.enterText(find.byKey(const Key('time-seconds')), '12');
    await p.open(1);
    (p.feed as TestFeed).report(2000);
    await t.tap(find.byKey(const Key('time-apply')));
    await t.pumpAndSettle();
    expect(p.positionMs, 2000);
    expect((p.feed as TestFeed).seeks, isEmpty);
    p.dispose();
  });

  testWidgets('The fine editor starts from a live point and can clear it', (
    t,
  ) async {
    final p = await setup(t, (context, p) async {
      await p.markPoint(SectionPoint.a);
      p.seek(8250);
      if (context.mounted) await sectionTools(context, p);
    });
    final slider = t.widget<RangeSlider>(find.byKey(const Key('repeat-range')));
    expect(slider.values.start, 5800);
    expect(slider.values.end, 8250);
    await t.tap(find.text('Clear section'));
    await t.pumpAndSettle();
    expect(p.pendingMark, isNull);
    expect(p.section, isNull);
    expect(p.intended, isTrue);
    p.dispose();
  });

  testWidgets(
    'Start and end accept precise values without opening a third page',
    (t) async {
      final p = await setup(t, sectionTools);
      for (final mark in {'start': '3.125', 'end': '6.25'}.entries) {
        await t.tap(find.byKey(Key('adjust-${mark.key}')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('time-seconds')), mark.value);
        await t.tap(find.byKey(const Key('time-apply')));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Repeat section'));
      await t.pumpAndSettle();
      expect(p.section?.startMs, 3125);
      expect(p.section?.endMs, 6250);
      expect(p.positionMs, 3125);
      p.dispose();
    },
  );
}
