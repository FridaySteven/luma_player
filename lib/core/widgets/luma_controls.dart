import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/localization/strings.dart';
import '../../app/theme/app_colors.dart';
import 'app_primary_bottom_sheet.dart';

/// One touch target and semantic label for toolbar, overlay and sheet actions.
final class ActionIcon extends StatelessWidget {
  const ActionIcon(
    this.icon,
    this.label,
    this.action, {
    this.active = false,
    this.size = 22,
    this.color,
    this.filled = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? action;
  final bool active;
  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: action,
    tooltip: label,
    isSelected: active,
    style: IconButton.styleFrom(
      foregroundColor: color ?? (active ? AppColors.primary : AppColors.white),
      disabledForegroundColor: AppColors.white.withValues(alpha: .39),
      backgroundColor: filled
          ? Colors.black.withValues(alpha: .35)
          : Colors.transparent,
      fixedSize: const Size.square(48),
      minimumSize: const Size.square(48),
      padding: EdgeInsets.zero,
    ),
    icon: Icon(icon, size: size),
  );
}

Future<T?> showTools<T>(
  BuildContext context,
  String title,
  WidgetBuilder child,
) => showAppPrimaryBottomSheet<T>(
  context: context,
  topRadius: 24,
  padding: EdgeInsets.zero,
  color: AppColors.sheet,
  barrierColor: Colors.black.withValues(alpha: .59),
  maxHeightFactor: .92,
  builder: (sheet) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 10,
          right: 10,
          top: 10,
          bottom: 16 + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(sheet).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.5,
                        ),
                      ),
                    ),
                  ),
                  ActionIcon(
                    LucideIcons.x,
                    sheet.strings.close,
                    () => Navigator.of(sheet).pop(),
                    size: 20,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            child(sheet),
          ],
        ),
      ),
    ),
  ),
);
