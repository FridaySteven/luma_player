import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';

/// Extra space around the timeline keeps both flags clear of nearby controls.
/// Scrubbing changes the preview only. The native player sees one final seek.
final class SeekRail extends StatelessWidget {
  const SeekRail({
    required this.player,
    required this.target,
    required this.scrub,
    super.key,
  });
  final PlayerSession player;
  final int? target;
  final void Function(int? target, bool commit) scrub;

  @override
  Widget build(BuildContext context) {
    final total = math.max(1, player.durationMs);
    final current = (target ?? player.positionMs).clamp(0, total);
    final active = player.canSeek;
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.max(1.0, box.maxWidth - 16);
        final portion = current / total;
        final section = player.section;
        final pending = player.pendingMark;
        final a =
            section?.startMs ??
            (pending?.point == SectionPoint.a ? pending?.ms : null);
        final b =
            section?.endMs ??
            (pending?.point == SectionPoint.b ? pending?.ms : null);
        final stagger = a != null && b != null && (b - a) * width / total < 20;
        Widget flag(String letter, int ms, {bool below = false}) => Positioned(
          left: width * (ms / total).clamp(0, 1),
          top: below ? 32 : 4,
          child: ExcludeSemantics(
            child: Container(
              key: Key('flag-$letter'),
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(5),
                boxShadow: const [
                  BoxShadow(color: Colors.black45, blurRadius: 4),
                ],
              ),
              child: Text(
                letter,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: AppColors.ink,
                  height: 1,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
        int position(Offset delta) {
          final ms = (((delta.dx - 8) / width).clamp(0, 1) * total).round();
          return section?.clamp(ms) ?? ms;
        }

        Widget line(double f, Color color, {double from = 0}) => Positioned(
          left: 8 + width * from,
          width: width * f,
          height: target == null ? 4 : 6,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
        );
        final radius = target == null ? 6.0 : 8.0;
        int bound(int ms) => section?.clamp(ms) ?? ms.clamp(0, total);
        String value(int ms) => '${timeLabel(ms)} / ${timeLabel(total)}';
        final ahead = bound(current + 5000);
        final back = bound(current - 5000);
        return Semantics(
          label: context.strings.position,
          value: value(current),
          increasedValue: active ? value(ahead) : null,
          decreasedValue: active ? value(back) : null,
          slider: true,
          enabled: active,
          onIncrease: active ? () => scrub(ahead, true) : null,
          onDecrease: active ? () => scrub(back, true) : null,
          child: GestureDetector(
            key: const Key('seek-rail'),
            behavior: HitTestBehavior.opaque,
            onTapUp: active
                ? (d) => scrub(position(d.localPosition), true)
                : null,
            onHorizontalDragStart: active
                ? (d) => scrub(position(d.localPosition), false)
                : null,
            onHorizontalDragUpdate: active
                ? (d) => scrub(position(d.localPosition), false)
                : null,
            onHorizontalDragEnd: active ? (_) => scrub(null, true) : null,
            onHorizontalDragCancel: () => scrub(null, false),
            child: SizedBox(
              height: 52,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  line(1, Colors.white24),
                  line(
                    (player.frame.buffered.inMilliseconds / total).clamp(0, 1),
                    Colors.white24,
                  ),
                  line(portion, active ? AppColors.primary : Colors.white54),
                  if (section != null) ...[
                    line(
                      (section.length / total).clamp(0, 1),
                      AppColors.primary.withValues(alpha: .5),
                      from: (section.startMs / total).clamp(0, 1),
                    ),
                  ],
                  for (final ms in [a, b].nonNulls)
                    Positioned(
                      left: 6.5 + width * (ms / total).clamp(0, 1),
                      width: 3,
                      height: 16,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  if (active)
                    Positioned(
                      left: 8 + width * portion - radius,
                      child: Container(
                        width: 2 * radius,
                        height: 2 * radius,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                          boxShadow: [
                            BoxShadow(blurRadius: 6, color: Colors.black45),
                          ],
                        ),
                      ),
                    ),
                  if (a != null) flag('A', a),
                  if (b != null) flag('B', b, below: stagger),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
