import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../router/swipe_back_page_transitions.dart';
import 'app_colors.dart';
import 'app_radius.dart';
import 'app_typography.dart';
import 'app_theme_extension.dart';

final class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final seed = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    );
    final colors = brightness == Brightness.dark ? seed.copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.ink,
      surface: AppColors.canvas,
      onSurface: AppColors.white,
      onSurfaceVariant: AppColors.secondaryText,
      surfaceContainerLow: AppColors.panel,
      surfaceContainer: AppColors.sheet,
      surfaceContainerHigh: AppColors.raised,
      surfaceContainerHighest: AppColors.raised,
      outlineVariant: AppColors.divider,
    ) : seed;
    return ThemeData(
      splashFactory: InkRipple.splashFactory,
      dividerColor: colors.outlineVariant,
      iconTheme: IconThemeData(size: 22, color: colors.onSurface),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.surfaceContainerHighest,
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceContainer,
        showDragHandle: false,
      ),
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SwipeBackPageTransitionsBuilder(),
          TargetPlatform.iOS: SwipeBackPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      scaffoldBackgroundColor: colors.surface,
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
      textTheme: AppTypography.textTheme(colors.onSurface),
      extensions: const [
        AppThemeExtension(
          success: AppColors.success,
          warning: AppColors.warning,
          destructive: AppColors.destructive,
        ),
      ],
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    );
  }
}
