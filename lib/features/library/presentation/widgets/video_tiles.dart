import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/media/app_image_source.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_checkbox.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../domain/local_video.dart';

final class VideoPoster extends StatefulWidget {
  const VideoPoster({
    required this.video,
    required this.library,
    this.large = false,
    super.key,
  });
  final LocalVideo video;
  final VideoLibrary library;
  final bool large;

  @override
  State<VideoPoster> createState() => _VideoPosterState();
}

final class _VideoPosterState extends State<VideoPoster> {
  late Future<Uint8List?> _photo = _load();
  Future<Uint8List?> _load() =>
      widget.library.thumbnail(widget.video, large: widget.large);

  @override
  void didUpdateWidget(VideoPoster oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.video.cacheKey != oldWidget.video.cacheKey ||
        widget.large != oldWidget.large ||
        widget.library != oldWidget.library) {
      _photo = _load();
    }
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FutureBuilder<Uint8List?>(
      key: ValueKey(widget.video.cacheKey),
      future: _photo,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        const fallback = ColoredBox(
          color: AppColors.raised,
          child: Center(child: Icon(LucideIcons.film, color: Colors.white38)),
        );
        if (bytes == null || bytes.isEmpty) return fallback;
        return AppImage(
          source: AppImageSource.memory(bytes),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          fallback: fallback,
          loading: fallback,
        );
      },
    ),
  );
}

final class ContinueCard extends StatelessWidget {
  const ContinueCard({
    required this.video,
    required this.library,
    required this.point,
    required this.onTap,
    this.onLongPress,
    this.selected,
    super.key,
  });
  final LocalVideo video;
  final WatchPoint point;
  final VideoLibrary library;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final elapsed = watchTimeLabel(point.positionMs);
    final total = watchTimeLabel(point.durationMs);
    final label = context.strings.continueWatching;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, ${video.title}, $elapsed / $total',
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Material(
        borderRadius: BorderRadius.circular(21),
        color: AppColors.panel,
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, bounds) {
            final height =
                (bounds.maxWidth * .52).clamp(184.0, 300.0) +
                (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 30) *
                    3;
            return SizedBox(
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoPoster(video: video, library: library, large: true),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x45000000),
                          Color(0x05000000),
                          Color(0xE807090F),
                        ],
                        stops: [0, .32, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 15,
                    left: 16,
                    right: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xA315171C),
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.history,
                              color: AppColors.primary,
                              size: 15,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    bottom: 17,
                    right: 18,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    video.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 21,
                                      height: 1.18,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -.6,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '$elapsed  /  $total',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFE4E6EA),
                                      fontWeight: FontWeight.w500,
                                      fontSize: 12.5,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (selected case final checked?)
                              AppCheckbox(
                                value: checked,
                                onChanged: (_) => onTap(),
                              )
                            else
                              const CircleAvatar(
                                radius: 23,
                                backgroundColor: AppColors.primary,
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 33,
                                  color: AppColors.ink,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _Progress(point.fraction, height: 4),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(onTap: onTap, onLongPress: onLongPress),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

final class _Progress extends StatelessWidget {
  const _Progress(this.progress, {this.height = 3});
  final double progress;
  final double height;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: progress,
    minHeight: height,
    backgroundColor: Colors.white30,
    color: AppColors.primary,
    borderRadius: BorderRadius.circular(8),
    stopIndicatorRadius: 0,
    trackGap: 0,
  );
}

final class VideoTile extends StatelessWidget {
  const VideoTile({
    required this.video,
    required this.library,
    required this.point,
    required this.grid,
    required this.onTap,
    required this.onMore,
    this.onLongPress,
    this.selected,
    super.key,
  });

  final LocalVideo video;
  final VideoLibrary library;
  final WatchPoint? point;
  final bool grid;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final VoidCallback? onLongPress;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final duration = point != null && point!.durationMs > 0
        ? point!.durationMs
        : video.durationMs;
    final isNew = point == null && video.recentlyAdded(DateTime.now());
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final small = width < 355 || scaler.scale(14) > 19;
    final time = duration > 0 ? watchTimeLabel(duration) : '--:--';
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(grid ? 14 : 11),
      child: AspectRatio(
        aspectRatio: grid ? 1.62 : 1.57,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoPoster(video: video, library: library),
            if (isNew)
              Positioned(
                left: 6,
                top: 6,
                child: AppStatusChip(
                  label: context.strings.newBadge,
                  compact: true,
                  tone: AppStatusTone.success,
                ),
              ),
            if (video.imported)
              const Positioned(
                top: 6,
                right: 6,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: Colors.black87,
                  child: Icon(
                    LucideIcons.folderOpen,
                    size: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
            if (point?.completed == true)
              const Positioned(
                left: 6,
                top: 6,
                child: CircleAvatar(
                  radius: 9,
                  backgroundColor: AppColors.primary,
                  child: Icon(
                    LucideIcons.check,
                    size: 13,
                    color: AppColors.ink,
                  ),
                ),
              ),
            Positioned(
              right: 6,
              bottom: point?.inProgress == true ? 9 : 6,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xCC0C0D10),
                  borderRadius: BorderRadius.circular(5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  time,
                  maxLines: 1,
                  textScaler: scaler.clamp(maxScaleFactor: 1.25),
                  style: const TextStyle(
                    color: Colors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontSize: 11.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (point?.inProgress == true)
              Positioned(
                left: 0,
                bottom: 0,
                right: 0,
                child: _Progress(point!.fraction),
              ),
          ],
        ),
      ),
    );

    final meta = <String>[
      if (video.extension.isNotEmpty) video.extension,
      if (video.resolution.isNotEmpty) video.resolution,
      if (!grid && !small && video.addedMs > 0)
        DateFormat.MMMd(
          Localizations.localeOf(context).languageCode,
        ).format(DateTime.fromMillisecondsSinceEpoch(video.addedMs)),
    ].join('  ·  ');
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          video.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColors.white,
            fontSize: grid ? 14.5 : 15.5,
            fontWeight: FontWeight.w600,
            height: 1.28,
            letterSpacing: -.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          meta.isEmpty ? context.strings.unknown : meta,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: grid ? 11.5 : 12,
            color: AppColors.secondaryText,
            height: 1.12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    final menu = selected != null
        ? ExcludeSemantics(
            child: AppCheckbox(
              key: ValueKey('select-${video.id}'),
              value: selected!,
              onChanged: (_) => onTap(),
            ),
          )
        : ActionIcon(
            LucideIcons.ellipsisVertical,
            context.strings.videoOptions,
            onMore,
            color: AppColors.secondaryText,
            size: 19,
            key: ValueKey('options-${video.id}'),
          );
    final body = grid
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(child: image),
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2, top: 4),
                      child: ExcludeSemantics(child: text),
                    ),
                  ),
                  menu,
                ],
              ),
            ],
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                SizedBox(
                  width: small
                      ? 96
                      : width >= 700
                      ? 158
                      : 122,
                  child: ExcludeSemantics(child: image),
                ),
                SizedBox(width: small ? 10 : 15),
                Expanded(child: ExcludeSemantics(child: text)),
                menu,
              ],
            ),
          );
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        button: true,
        selected: selected,
        label: [
          video.title,
          if (video.imported) context.strings.inLuma,
          if (meta.isNotEmpty) meta,
          if (isNew) context.strings.newBadge,
          if (point?.inProgress == true) watchTimeLabel(point!.positionMs),
          time,
        ].join(', '),
        onTap: onTap,
        onLongPress: onLongPress,
        child: InkWell(
          excludeFromSemantics: true,
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          onLongPress: onLongPress,
          child: body,
        ),
      ),
    );
  }
}
