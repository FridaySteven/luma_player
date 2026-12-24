import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_player/app/localization/generated/app_localizations.dart';
import 'package:luma_player/app/theme/app_theme.dart';
import 'package:luma_player/core/widgets/app_button.dart';
import 'package:luma_player/core/widgets/app_lazy_list_status.dart';
import 'package:luma_player/core/widgets/app_refresh_scroll_view.dart';
import 'package:luma_player/core/widgets/app_text_field.dart';

Widget shell(Widget child) => MaterialApp(
  theme: AppTheme.dark(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('buttons ignore busy and disabled taps, fields validate', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    var pressed = 0;
    await tester.pumpWidget(
      shell(
        Form(
          key: form,
          child: Column(
            children: [
              AppButton.primary(
                label: 'Wait',
                isLoading: true,
                onPressed: () => pressed++,
              ),
              const AppButton.outline(label: 'Unavailable', onPressed: null),
              AppButton.compact(label: 'Retry', onPressed: () => pressed++),
              AppTextField(
                validator: (value) => (value ?? '').isEmpty ? 'Required' : null,
              ),
            ],
          ),
        ),
      ),
    );
    for (final label in ['Wait', 'Unavailable', 'Retry']) {
      await tester.tap(find.text(label));
    }
    expect(pressed, 1);
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'test');
    expect(form.currentState!.validate(), isTrue);
  });

  for (final empty in [true, false]) {
    testWidgets(
      empty
          ? 'refresh completes on empty content'
          : 'refresh completes on long lists',
      (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          shell(
            AppRefreshScrollView(
              onRefresh: () async {
                calls++;
                await Future<void>.delayed(const Duration(milliseconds: 150));
              },
              slivers: [
                if (empty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: AppLazyListStatus(
                      type: AppLazyListStatusType.emptyList,
                      title: 'No videos',
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: 60,
                    itemBuilder: (_, i) =>
                        SizedBox(height: 60, child: Text(i.toString())),
                  ),
              ],
            ),
          ),
        );
        await tester.dragFrom(const Offset(300, 120), const Offset(0, 440));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(find.text(empty ? 'No videos' : '0'), findsOneWidget);
      },
    );
  }
  testWidgets('retry from error and show list loading state', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      shell(
        AppLazyListStatus(
          type: AppLazyListStatusType.error,
          title: 'Couldn’t load',
          message: 'Try again later',
          actionLabel: 'Retry',
          onAction: () => calls++,
        ),
      ),
    );
    await tester.tap(find.text('Retry'));
    expect(calls, 1);
    await tester.pumpWidget(
      shell(const AppLazyListStatus(type: AppLazyListStatusType.loadingMore)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
