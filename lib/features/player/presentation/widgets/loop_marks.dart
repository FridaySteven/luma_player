import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';

/// The segmented pill stays the same width when the two marks become a loop.
/// A null point clears the pending mark or active loop without seeking.
final class LoopMarks extends StatelessWidget {
  const LoopMarks({required this.player, required this.onMark, super.key});
  final PlayerSession player;
  final ValueChanged<SectionPoint?> onMark;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final section = player.section;
    final pending = player.pendingMark;
    final enabled = player.canMark;
    final emphasized = pending != null || section != null;
    Widget button({
      required String key,
      required String label,
      required Widget child,
      required VoidCallback? action,
      String? value,
      bool? selected,
    }) => Semantics(
      button: true,
      selected: selected,
      label: label,
      enabled: action != null,
      value: value,
      excludeSemantics: true,
      onTap: action,
      child: Tooltip(
        message: label,
        child: InkWell(
          key: Key(key),
          borderRadius: BorderRadius.circular(20),
          onTap: action,
          child: Center(child: child),
        ),
      ),
    );

    Widget mark(SectionPoint point) {
      final selected = pending?.point == point;
      final a = point == SectionPoint.a;
      final target = button(
        key: 'mark-${point.name}',
        action: enabled ? () => onMark(point) : null,
        label: a ? s.abMarkA : s.abMarkB,
        selected: selected,
        value: selected ? preciseTimeLabel(pending!.ms) : null,
        child: Container(
          height: 28,
          width: 42,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : null,
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              a ? 'A' : 'B',
              style: TextStyle(
                height: 1.1,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: !enabled
                    ? Colors.white38
                    : selected
                    ? AppColors.ink
                    : Colors.white,
              ),
            ),
          ),
        ),
      );
      final report = player.diagnostics;
      return Expanded(
        child: report == null || enabled
            ? target
            : Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) => report.action(
                  a ? PlaybackAction.markA : PlaybackAction.markB,
                ),
                child: target,
              ),
      );
    }

    return SizedBox(
      width: 96,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 34,
            decoration: BoxDecoration(
              color: section == null
                  ? Colors.black38
                  : AppColors.primary.withValues(alpha: .20),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: emphasized
                    ? AppColors.primary.withValues(alpha: .7)
                    : Colors.white38,
              ),
            ),
          ),
          if (section == null) ...[
            if (!emphasized)
              Container(width: 1, height: 14, color: Colors.white30),
            Row(children: [mark(SectionPoint.a), mark(SectionPoint.b)]),
          ] else
            button(
              key: 'clear-loop',
              label: s.abRemove,
              value:
                  '${preciseTimeLabel(section.startMs)} – ${preciseTimeLabel(section.endMs)}',
              action: () => onMark(null),
              child: const SizedBox(
                width: 76,
                height: 28,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'A–B',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(LucideIcons.x, size: 16, color: AppColors.primary),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
