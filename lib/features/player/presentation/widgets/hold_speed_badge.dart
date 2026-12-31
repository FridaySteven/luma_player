import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../domain/playback_rules.dart';

/// The full strip tracks the finger. Once locked, only the rate and padlock
/// remain, above the transport controls when those are visible.
final class HoldSpeedBadge extends StatelessWidget {
  const HoldSpeedBadge({
    required this.speed,
    required this.expanded,
    required this.locked,
    required this.controls,
    super.key,
  });

  final double speed;
  final bool expanded;
  final bool locked;
  final bool controls;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final low = MediaQuery.sizeOf(context).height < 475;
    final choices = expanded ? holdSpeeds : [speed];
    return SafeArea(
      minimum: const EdgeInsets.only(left: 12, right: 12, bottom: 10),
      child: Padding(
        padding: EdgeInsets.only(bottom: controls ? (low ? 108 : 178) : 0),
        child: Align(
          alignment: Alignment.bottomRight,
          child: Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label: locked ? s.speedLocked : s.speed,
            value: speedLabel(speed),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                key: const Key('fast-forward-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xE0171A20),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locked)
                      const Padding(
                        padding: EdgeInsets.only(left: 4, right: 5),
                        child: Icon(
                          LucideIcons.lockKeyhole,
                          key: Key('speed-lock-badge'),
                          color: AppColors.primary,
                          size: 16,
                        ),
                      ),
                    for (final rate in choices) ...[
                      if (rate != choices.first)
                        Container(width: 1, height: 13, color: Colors.white24),
                      DecoratedBox(
                        key: ValueKey('hold-rate-$rate'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: rate == speed && expanded
                              ? AppColors.primary
                              : Colors.transparent,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          child: Text(
                            speedLabel(rate),
                            style: TextStyle(
                              color: rate == speed && expanded
                                  ? AppColors.ink
                                  : Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
