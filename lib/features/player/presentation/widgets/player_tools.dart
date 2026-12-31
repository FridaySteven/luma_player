import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/generated/app_localizations.dart';
import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_list_row.dart';
import '../../../../core/widgets/app_primary_bottom_sheet.dart';
import '../../../../core/widgets/app_switch.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../../library/presentation/widgets/video_tiles.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';

enum PlayerTool {
  diagnostics,
  stop,
  speed,
  repeat,
  sleep,
  section,
  jump,
  background,
  softwareVideo,
  orientation,
  fit,
  guide,
  tracks,
  details,
  queue,
  lock,
  pip,
}

String repeatLabel(AppLocalizations s, QueueRepeat repeat) => switch (repeat) {
  QueueRepeat.off => s.playOnce,
  QueueRepeat.single => s.repeatOne,
  QueueRepeat.all => s.repeatAll,
};

Future<PlayerTool?> playbackTools(
  BuildContext context,
  PlayerSession player, {
  required bool lockedDirection,
  required bool fill,
}) {
  final s = context.strings;
  final feed = player.feed;
  return showTools<PlayerTool>(context, s.options, (sheet) {
    void select(PlayerTool value) => Navigator.pop(sheet, value);
    Widget quick(
      IconData icon,
      String label,
      PlayerTool value, {
      bool active = false,
      bool enabled = true,
    }) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            container: true,
            excludeSemantics: true,
            button: true,
            enabled: enabled,
            selected: value == PlayerTool.stop ? null : active,
            label: label,
            onTap: enabled ? () => select(value) : null,
            child: Material(
              borderRadius: BorderRadius.circular(14),
              color: AppColors.raised,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: enabled ? () => select(value) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 15,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        color: !enabled
                            ? Colors.white30
                            : active
                            ? AppColors.primary
                            : AppColors.white,
                      ),
                      const SizedBox(height: 9),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: enabled ? AppColors.white : Colors.white38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget row(
      IconData icon,
      String label,
      PlayerTool action, {
      String? note,
      bool? on,
      bool enabled = true,
    }) {
      void activate() => select(action);
      final content = AppListRow(
        title: label,
        subtitle: note,
        enabled: enabled,
        leading: Icon(
          icon,
          size: 21,
          color: on == true ? AppColors.primary : AppColors.secondaryText,
        ),
        trailing: on == null
            ? null
            : AppSwitch(
                value: on,
                onChanged: enabled ? (_) => select(action) : null,
              ),
        onTap: enabled ? activate : null,
      );
      if (on == null) return content;
      // Announce the row and its switch as a single named control.
      return Semantics(
        container: true,
        excludeSemantics: true,
        label: label,
        hint: note,
        toggled: on,
        enabled: enabled,
        onTap: enabled ? activate : null,
        child: content,
      );
    }

    return ListenableBuilder(
      listenable: player,
      builder: (context, child) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (player.diagnostics != null)
            row(LucideIcons.bug, s.playbackDiagnostics, PlayerTool.diagnostics),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                quick(
                  LucideIcons.moon,
                  s.sleep,
                  PlayerTool.sleep,
                  active: player.deadline != null,
                ),
                quick(
                  LucideIcons.repeat,
                  s.abRepeat,
                  PlayerTool.section,
                  active: player.section != null || player.pendingMark != null,
                  enabled: player.canMark,
                ),
                quick(
                  LucideIcons.circleStop,
                  s.stop,
                  PlayerTool.stop,
                  enabled: !player.stopped,
                ),
              ],
            ),
          ),
          if (player.deadline != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                s.sleepRemaining(timeLabel(player.secondsLeft * 1000)),
                style: const TextStyle(color: AppColors.primary),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 7, 14, 2),
            child: Row(
              children: [
                ActionIcon(
                  feed.muted ? LucideIcons.volumeX : LucideIcons.volume2,
                  feed.muted ? s.unmute : s.mute,
                  feed.toggleMute,
                ),
                Expanded(
                  child: MergeSemantics(
                    child: Semantics(
                      label: s.volume,
                      child: Slider(
                        value: feed.volume,
                        onChanged: feed.setVolume,
                        semanticFormatterCallback: (value) =>
                            '${(value * 100).round()}%',
                      ),
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Text(
                    '${(feed.volume * 100).round()}%',
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 6),
          row(
            LucideIcons.headphones,
            s.background,
            PlayerTool.background,
            on: feed.backgroundAudioEnabled,
            note: feed.backgroundAudioEnabled ? s.backgroundHint : null,
          ),
          row(
            LucideIcons.smartphone,
            s.lockDirection,
            PlayerTool.orientation,
            on: lockedDirection,
          ),
          row(LucideIcons.expand, s.fill, PlayerTool.fit, on: fill),
          row(LucideIcons.lockKeyhole, s.screenLock, PlayerTool.lock),
          const Divider(height: 8),
          row(LucideIcons.listVideo, s.playlist, PlayerTool.queue),
          row(
            LucideIcons.clock3,
            s.jumpTo,
            PlayerTool.jump,
            enabled: player.canSeek,
          ),
          row(
            LucideIcons.captions,
            s.audioSubtitles,
            PlayerTool.tracks,
            enabled: player.ready,
          ),
          row(
            LucideIcons.cpu,
            s.softwareVideo,
            PlayerTool.softwareVideo,
            on: player.preferences.allowSoftwareVideo,
            note: s.softwareVideoHint,
          ),
          row(LucideIcons.hand, s.gestures, PlayerTool.guide),
          row(LucideIcons.info, s.videoInfo, PlayerTool.details),
        ],
      ),
    );
  });
}

Future<void> speedTools(BuildContext context, PlayerSession player) async {
  final s = context.strings;
  final chosen = await showTools<double>(
    context,
    s.speed,
    (sheet) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final value in const [
            .1,
            .25,
            .5,
            .75,
            1.0,
            1.25,
            1.5,
            1.75,
            2.0,
            2.5,
            3.0,
            4.0,
          ])
            ChoiceChip(
              label: Text(speedLabel(value)),
              selected: player.feed.speed == value,
              showCheckmark: false,
              labelPadding: const EdgeInsets.symmetric(horizontal: 12),
              onSelected: (_) => Navigator.pop(sheet, value),
            ),
        ],
      ),
    ),
  );
  if (player.active && chosen != null) player.feed.setSpeed(chosen);
}

Future<void> repeatTools(BuildContext context, PlayerSession player) async {
  final s = context.strings;
  final choice = await showTools<QueueRepeat>(
    context,
    s.repeat,
    (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final mode in QueueRepeat.values)
          AppListRow(
            title: repeatLabel(s, mode),
            leading: Icon(switch (mode) {
              QueueRepeat.off => LucideIcons.listVideo,
              QueueRepeat.single => LucideIcons.repeat1,
              QueueRepeat.all => LucideIcons.repeat,
            }),
            trailing: mode == player.repeat && player.section == null
                ? const Icon(LucideIcons.check, color: AppColors.primary)
                : const SizedBox.shrink(),
            onTap: () => Navigator.pop(sheet, mode),
          ),
      ],
    ),
  );
  if (!player.active || choice == null) return;
  player.setRepeat(choice);
}

Future<void> gestureGuide(BuildContext context) {
  final s = context.strings;
  return showTools<void>(
    context,
    s.gestures,
    (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final entry in [
          (LucideIcons.mousePointerClick, s.tapGuide),
          (LucideIcons.moveHorizontal, s.seekGuide),
          (LucideIcons.sun, s.brightnessGuide),
          (LucideIcons.volume2, s.volumeGuide),
          (LucideIcons.repeat, s.abGuide),
          (LucideIcons.chevronsRight, s.doubleGuide),
          (LucideIcons.fastForward, s.holdGuide),
          (LucideIcons.zoomIn, s.zoomGuide),
        ])
          AppListRow(
            title: entry.$2,
            leading: Icon(entry.$1, color: AppColors.primary),
          ),
        const SizedBox(height: 8),
        AppButton.primary(
          label: s.done,
          width: double.infinity,
          onPressed: () => Navigator.pop(sheet),
        ),
      ],
    ),
  );
}

Future<void> queueTools(BuildContext context, PlayerSession player) async {
  final selected = await showAppPrimaryBottomSheet<int>(
    context: context,
    color: AppColors.sheet,
    topRadius: 24,
    maxHeightFactor: .89,
    padding: EdgeInsets.zero,
    builder: (_) => _QueueList(player),
  );
  if (player.active && selected != null && selected != player.index) {
    await player.open(selected);
  }
}

final class _QueueList extends StatefulWidget {
  const _QueueList(this.player);
  final PlayerSession player;

  @override
  State<_QueueList> createState() => _QueueListState();
}

final class _QueueListState extends State<_QueueList> {
  PlayerSession get player => widget.player;
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: (player.index - 1).clamp(0, player.count) * _rowHeight,
  );
  double _rowHeight = 76;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext sheet) {
    _rowHeight =
        76 + (MediaQuery.textScalerOf(sheet).scale(16) - 16).clamp(0, 56) * 2.8;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 10, 5),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sheet.strings.playlist,
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
              ),
              ActionIcon(
                LucideIcons.x,
                sheet.strings.close,
                () => Navigator.pop(sheet),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListenableBuilder(
            listenable: player,
            builder: (context, child) => ListView.builder(
              shrinkWrap: true,
              controller: _scroll,
              itemExtent: _rowHeight,
              itemCount: player.count,
              itemBuilder: (context, i) {
                final video = player.queue.items[i];
                return ListTile(
                  selected: i == player.index,
                  onTap: () => Navigator.pop(sheet, i),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 76,
                      height: 49,
                      child: VideoPoster(video: video, library: player.library),
                    ),
                  ),
                  title: Text(
                    video.title,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  subtitle: Text(timeLabel(video.durationMs), maxLines: 1),
                  trailing: i == player.index
                      ? Icon(
                          LucideIcons.audioLines,
                          semanticLabel: sheet.strings.nowPlaying,
                        )
                      : null,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

typedef _TrackChoice = ({bool audio, FeedTrack? track});
Future<bool> trackTools(BuildContext context, PlayerSession player) async {
  final s = context.strings;
  final token = player.generation;
  final tracks = await player.feed.getTracks();
  if (!context.mounted || !player.active || token != player.generation) {
    return true;
  }
  final choice = await showTools<_TrackChoice>(context, s.audioSubtitles, (
    sheet,
  ) {
    Widget option(bool audio, FeedTrack? track, bool selected) => AppListRow(
      title: track?.label ?? (audio ? s.automatic : s.off),
      trailing: selected
          ? const Icon(LucideIcons.check, color: AppColors.primary)
          : const SizedBox.shrink(),
      onTap: () => Navigator.pop(sheet, (audio: audio, track: track)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: s.audioTrack),
        if (tracks.audio.isEmpty)
          AppListRow(title: s.noAudio)
        else ...[
          option(true, null, !tracks.audio.any((it) => it.selected)),
          for (final track in tracks.audio) option(true, track, track.selected),
        ],
        const Divider(),
        AppSectionHeader(title: s.subtitles),
        if (tracks.subtitles.isEmpty)
          AppListRow(title: s.noSubtitles)
        else ...[
          option(false, null, !tracks.subtitles.any((it) => it.selected)),
          for (final track in tracks.subtitles)
            option(false, track, track.selected),
        ],
      ],
    );
  });
  if (!player.active || choice == null || token != player.generation) {
    return true;
  }
  return choice.audio
      ? player.feed.selectAudioTrack(choice.track)
      : player.feed.selectSubtitleTrack(choice.track);
}
