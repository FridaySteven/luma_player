import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/generated/app_localizations.dart';
import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_label_value.dart';
import '../../../../core/widgets/app_list_row.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../domain/local_video.dart';

enum LibraryAction { import, refresh, request }

enum VideoAction { play, restart, forget, details, remove }

Future<LibraryAction?> addVideoTools(
  BuildContext context,
  LibraryAccess access,
) {
  final s = context.strings;
  return showTools<LibraryAction>(
    context,
    s.importTitle,
    (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppListRow(
          title: s.importFiles,
          subtitle: s.importHelp,
          leading: const Icon(LucideIcons.folderOpen, color: AppColors.primary),
          onTap: () => Navigator.pop(sheet, LibraryAction.import),
        ),
        AppListRow(
          title: s.refreshLibrary,
          leading: const Icon(LucideIcons.refreshCw),
          onTap: () => Navigator.pop(sheet, LibraryAction.refresh),
        ),
        if (access != LibraryAccess.full)
          AppListRow(
            title: access == LibraryAccess.limited
                ? s.selectMore
                : s.manageAccess,
            leading: const Icon(LucideIcons.images),
            onTap: () => Navigator.pop(sheet, LibraryAction.request),
          ),
      ],
    ),
  );
}

String orderLabel(AppLocalizations s, LibraryOrder order) => switch (order) {
  LibraryOrder.recent => s.orderDate,
  LibraryOrder.title => s.orderName,
  LibraryOrder.duration => s.orderLength,
  LibraryOrder.lastPlayed => s.orderWatched,
};

Future<LibraryOrder?> sortingTools(
  BuildContext context,
  LibraryOrder selected,
) {
  final s = context.strings;
  return showTools<LibraryOrder>(
    context,
    s.sortBy,
    (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final value in LibraryOrder.values)
          AppListRow(
            title: orderLabel(s, value),
            leading: Icon(switch (value) {
              LibraryOrder.recent => LucideIcons.calendarDays,
              LibraryOrder.title => LucideIcons.arrowDownAZ,
              LibraryOrder.duration => LucideIcons.clock3,
              LibraryOrder.lastPlayed => LucideIcons.history,
            }, size: 20),
            trailing: selected == value
                ? const Icon(LucideIcons.check, color: AppColors.primary)
                : const SizedBox.shrink(),
            onTap: () => Navigator.pop(sheet, value),
          ),
      ],
    ),
  );
}

Future<VideoAction?> videoTools(
  BuildContext context,
  LocalVideo item,
  WatchPoint? watch,
) {
  final s = context.strings;
  return showTools<VideoAction>(context, item.name, (sheet) {
    Widget option(VideoAction value, String label, IconData icon) => AppListRow(
      title: label,
      leading: Icon(icon, size: 20),
      onTap: () => Navigator.pop(sheet, value),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        option(VideoAction.play, s.playVideo, LucideIcons.play),
        if (watch?.inProgress == true)
          option(VideoAction.restart, s.playStart, LucideIcons.rotateCcw),
        if (watch != null)
          option(VideoAction.forget, s.resetProgress, LucideIcons.history),
        option(VideoAction.details, s.videoInfo, LucideIcons.info),
        option(
          VideoAction.remove,
          item.imported ? s.removeCopy : s.deleteVideo,
          LucideIcons.trash2,
        ),
      ],
    );
  });
}

Future<void> showVideoDetails(
  BuildContext context,
  LocalVideo video,
  WatchPoint? watch,
) {
  final s = context.strings;
  final duration = (watch?.durationMs ?? 0) > 0
      ? watch!.durationMs
      : video.durationMs;
  return showTools<void>(
    context,
    video.name,
    (sheet) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLabelValue(
            label: s.type,
            value: video.extension.isEmpty ? s.unknown : video.extension,
          ),
          AppLabelValue(
            label: s.duration,
            value: duration > 0 ? watchTimeLabel(duration) : s.unknown,
          ),
          if (video.width > 0 && video.height > 0)
            AppLabelValue(
              label: s.resolution,
              value: '${video.width} × ${video.height}',
            ),
          if (video.bytes > 0)
            AppLabelValue(
              label: s.fileSize,
              value: video.bytes > 1 << 30
                  ? '${(video.bytes / (1 << 30)).toStringAsFixed(2)} GB'
                  : '${(video.bytes / (1 << 20)).toStringAsFixed(1)} MB',
            ),
          if (video.addedMs > 0)
            AppLabelValue(
              label: s.added,
              value: DateFormat.yMMMd(
                Localizations.localeOf(context).languageCode,
              ).format(DateTime.fromMillisecondsSinceEpoch(video.addedMs)),
            ),
          AppLabelValue(
            label: s.location,
            value: video.imported ? s.inLuma : s.onDevice,
          ),
          if (watch != null)
            AppLabelValue(
              label: s.lastPosition,
              value: watch.completed
                  ? s.completed
                  : watchTimeLabel(watch.positionMs),
            ),
          const SizedBox(height: 14),
          AppButton.primary(
            label: s.done,
            width: double.infinity,
            onPressed: () => Navigator.pop(sheet),
          ),
        ],
      ),
    ),
  );
}

final class LibraryToolbar extends StatelessWidget {
  const LibraryToolbar({
    required this.view,
    required this.searching,
    required this.count,
    required this.onSort,
    required this.onLayout,
    super.key,
  });
  final LibraryView view;
  final bool searching;
  final int count;
  final VoidCallback onSort;
  final ValueChanged<LibraryView> onLayout;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final title = searching ? s.results : s.videos;
    Widget choice(LibraryView mode, String text, IconData icon) {
      final selected = view == mode;
      return Semantics(
        selected: selected,
        child: IconButton(
          tooltip: text,
          onPressed: () => onLayout(mode),
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            minimumSize: const Size(43, 36),
            fixedSize: const Size(43, 36),
            padding: EdgeInsets.zero,
            backgroundColor: selected ? AppColors.raised : Colors.transparent,
            foregroundColor: selected
                ? AppColors.white
                : AppColors.secondaryText,
          ),
          icon: Icon(icon, size: 18),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: title,
                style: const TextStyle(
                  fontSize: 20,
                  letterSpacing: -.6,
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: '   $count',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.secondaryText,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ActionIcon(
          LucideIcons.arrowDownWideNarrow,
          s.sortBy,
          onSort,
          size: 20,
          color: AppColors.secondaryText,
        ),
        const SizedBox(width: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: AppColors.panel,
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Row(
              children: [
                choice(LibraryView.list, s.listLayout, LucideIcons.list),
                choice(LibraryView.grid, s.gridLayout, LucideIcons.layoutGrid),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
