import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../data/device_levels.dart';
import '../level_controller.dart';

final class LevelIndicator extends StatelessWidget {
  const LevelIndicator(this.controller, {super.key});
  final LevelController controller;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SafeArea(
      minimum: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: const Alignment(0, -.45),
        child: ValueListenableBuilder<LevelFeedback?>(
          valueListenable: controller,
          builder: (context, feedback, _) => AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 130),
            child: feedback == null ? null : _pill(context, feedback),
          ),
        ),
      ),
    ),
  );

  Widget _pill(BuildContext context, LevelFeedback feedback) {
    final s = context.strings;
    final light = feedback.level == DeviceLevel.brightness;
    final fraction = feedback.value;
    final percent = fraction == null ? null : '${(100 * fraction).round()}%';
    final unavailable = light ? s.brightnessUnavailable : s.volumeUnavailable;
    final label = light ? s.brightness : s.mediaVolume;
    return Semantics(
      liveRegion: true,
      excludeSemantics: true,
      label: percent == null ? unavailable : label,
      value: percent,
      child: Container(
        key: Key('level-${feedback.level.name}'),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: const Color(0xE31A1D22),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              light
                  ? LucideIcons.sun
                  : fraction == 0
                  ? LucideIcons.volumeX
                  : LucideIcons.volume2,
              color: AppColors.primary,
              size: 19,
            ),
            const SizedBox(width: 10),
            if (fraction != null) ...[
              SizedBox(
                width: 94,
                child: LinearProgressIndicator(
                  minHeight: 5,
                  value: fraction,
                  color: AppColors.primary,
                  backgroundColor: Colors.white24,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Text(
                percent ?? unavailable,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  height: 1.15,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
