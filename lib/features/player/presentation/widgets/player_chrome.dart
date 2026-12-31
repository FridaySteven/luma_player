import 'package:flutter/material.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../../library/domain/local_video.dart';
import '../../domain/playback_rules.dart';
import '../player_session.dart';
import 'loop_marks.dart';
import 'player_tools.dart';
import 'seek_rail.dart';

final class PlayerChrome extends StatelessWidget {
  const PlayerChrome({
    required this.player,
    required this.onBack,
    required this.onMenu,
    required this.onTool,
    required this.onMark,
    required this.onRotate,
    required this.onScrub,
    required this.scrubTarget,
    required this.zoom,
    required this.resetZoom,
    required this.quality,
    super.key,
  });

  final PlayerSession player;
  final VoidCallback onBack, onMenu, onRotate, resetZoom;
  final ValueChanged<PlayerTool> onTool;
  final ValueChanged<SectionPoint?> onMark;
  final void Function(int? value, bool commit) onScrub;
  final int? scrubTarget;
  final double zoom;
  final String? quality;

  Widget _lockButton(BuildContext context) => ActionIcon(
    LucideIcons.lockKeyhole,
    context.strings.screenLock,
    () => onTool(PlayerTool.lock),
    key: const Key('lock-controls'),
    size: 19,
  );

  Widget _topBar(BuildContext context, bool low, bool lockAbove) {
    final s = context.strings;
    final video = player.video;
    final caption = [
      '${player.index + 1} / ${player.count}',
      if (video.extension.isNotEmpty) video.extension,
      if (quality != null)
        quality!
      else if (video.resolution.isNotEmpty)
        video.resolution,
    ].join('   ·   ');
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: low ? 0 : 6),
      child: Row(
        children: [
          ActionIcon(
            LucideIcons.chevronLeft,
            s.back,
            onBack,
            key: const Key('player-back'),
            size: 27,
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.32,
                  ),
                ),
                if (!low || quality != null)
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
              ],
            ),
          ),
          if (lockAbove) _lockButton(context),
          ActionIcon(
            LucideIcons.pictureInPicture2,
            s.pip,
            player.ready ? () => onTool(PlayerTool.pip) : null,
            key: const Key('pip'),
          ),
          ActionIcon(
            LucideIcons.ellipsis,
            s.more,
            onMenu,
            key: const Key('more'),
            size: 25,
          ),
        ],
      ),
    );
  }

  Widget _time(int value, {bool faded = false}) => Text(
    timeLabel(value),
    maxLines: 1,
    style: TextStyle(
      fontWeight: FontWeight.w500,
      fontSize: 13,
      height: 1.2,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: faded ? Colors.white70 : Colors.white,
    ),
  );

  /// The gesture detector wraps this button so a drag or pinch starting
  /// inside its bounds competes with a tap in the same gesture arena.
  Widget centerButton(BuildContext context, Size viewport) {
    if (player.failed ||
        (player.loading && !player.ready) ||
        scrubTarget != null ||
        viewport.height < 270) {
      return const SizedBox.shrink();
    }
    final low = viewport.height < 475;
    return Align(
      alignment: low ? const Alignment(0, -.14) : Alignment.center,
      // An existing frame can briefly buffer when playback resumes. Keep
      // the same tap target mounted through the transition.
      child: Stack(
        alignment: Alignment.center,
        children: [
          _toggle(context, center: true, compact: low),
          if (player.loading && player.intended)
            Positioned.fill(
              child: IgnorePointer(
                child: CircularProgressIndicator(
                  semanticsLabel: context.strings.preparing,
                  strokeWidth: 2.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toggle(
    BuildContext context, {
    bool center = false,
    bool compact = false,
  }) {
    final s = context.strings;
    final play = player.intended;
    final replay = player.ended || player.stopped;
    final icon = replay
        ? Icons.replay_rounded
        : play
        ? Icons.pause_rounded
        : Icons.play_arrow_rounded;
    final diameter = center ? (compact ? 62.0 : 76.0) : (compact ? 48.0 : 56.0);
    return Semantics(
      button: true,
      label: replay
          ? s.replay
          : play
          ? s.pause
          : s.play,
      excludeSemantics: true,
      onTap: player.playPause,
      child: Material(
        type: MaterialType.circle,
        color: center ? Colors.transparent : AppColors.primary,
        child: InkWell(
          key: Key(center ? 'center-play' : 'bottom-play'),
          customBorder: const CircleBorder(),
          overlayColor: center
              ? const WidgetStatePropertyAll(Colors.transparent)
              : null,
          onTap: player.playPause,
          child: SizedBox.square(
            dimension: diameter,
            child: Icon(
              icon,
              size: center ? (compact ? 38 : 46) : 34,
              color: center ? Colors.white : AppColors.ink,
              shadows: center
                  ? const [Shadow(color: Colors.black54, blurRadius: 5)]
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(
    BuildContext context,
    bool low,
    bool landscape,
    double safeWidth,
  ) {
    final s = context.strings;
    final feed = player.feed;
    final position = scrubTarget ?? player.positionMs;
    Widget jump(Widget child) => Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: player.canSeek,
      label: s.jumpTo,
      value: '${timeLabel(position)} / ${timeLabel(player.durationMs)}',
      onTap: player.canSeek ? () => onTool(PlayerTool.jump) : null,
      child: Tooltip(
        message: s.jumpTo,
        child: InkWell(
          key: const Key('jump-to-time'),
          borderRadius: BorderRadius.circular(10),
          onTap: player.canSeek ? () => onTool(PlayerTool.jump) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              alignment: Alignment.centerLeft,
              child: child,
            ),
          ),
        ),
      ),
    );
    final section = player.section;
    final repeatActive = section != null || player.repeat != QueueRepeat.off;
    final rail = SeekRail(player: player, target: scrubTarget, scrub: onScrub);
    final diagnostics = player.diagnostics;
    final seek = diagnostics == null
        ? rail
        : Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => diagnostics.action(PlaybackAction.timeline),
            child: rail,
          );
    final lock = _lockButton(context);
    final loop = ActionIcon(
      player.repeat == QueueRepeat.single
          ? LucideIcons.repeat1
          : LucideIcons.repeat,
      s.repeat,
      () => onTool(PlayerTool.repeat),
      active: repeatActive,
      key: const Key('repeat'),
      size: 20,
    );
    final speed = TextButton(
      key: const Key('speed'),
      onPressed: () => onTool(PlayerTool.speed),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: feed.speed == 1 ? Colors.white : AppColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          speedLabel(feed.speed),
          maxLines: 1,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
    final quick = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 48, child: speed),
        LoopMarks(player: player, onMark: onMark),
      ],
    );
    // Keep the transport on its own line when the landscape window is
    // too narrow for all actions. A third line would cover the center tap.
    final quickOnRail = low && safeWidth < 512;
    final narrow = safeWidth < 372;
    final stackTimes =
        narrow ||
        safeWidth <
            266 +
                MediaQuery.textScalerOf(context).scale(13) *
                    (player.durationMs >= 3600000 ? 10 : 7.5);
    final timePair = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_time(position), _time(player.durationMs, faded: true)],
    );
    Widget compactTime(int value, {bool faded = false}) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: safeWidth * .21),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: _time(value, faded: faded),
      ),
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 970),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            narrow ? 6 : 14,
            0,
            narrow ? 6 : 14,
            low ? 3 : 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (quickOnRail)
                Row(
                  children: [
                    jump(
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: safeWidth * .20,
                          maxHeight: 44,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: timePair,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(child: seek),
                    quick,
                  ],
                )
              else if (low)
                Row(
                  children: [
                    jump(compactTime(position)),
                    const SizedBox(width: 8),
                    Expanded(child: seek),
                    const SizedBox(width: 8),
                    compactTime(player.durationMs, faded: true),
                  ],
                )
              else ...[
                Padding(
                  padding: EdgeInsets.only(left: narrow ? 4 : 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: jump(
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: stackTimes
                                  ? timePair
                                  : Row(
                                      children: [
                                        _time(position),
                                        const Text(
                                          '   /   ',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.white38,
                                          ),
                                        ),
                                        _time(player.durationMs, faded: true),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      quick,
                      loop,
                      lock,
                    ],
                  ),
                ),
                seek,
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ActionIcon(
                    feed.muted ? LucideIcons.volumeX : LucideIcons.volume2,
                    feed.muted ? s.unmute : s.mute,
                    feed.toggleMute,
                    key: const Key('mute'),
                    size: 22,
                  ),
                  if (quickOnRail) loop else if (low) quick,
                  ActionIcon(
                    Icons.skip_previous_rounded,
                    s.previous,
                    player.previous == null ? null : () => player.skip(-1),
                    key: const Key('previous'),
                    size: 34,
                  ),
                  _toggle(context, compact: low),
                  ActionIcon(
                    Icons.skip_next_rounded,
                    s.next,
                    player.next == null ? null : () => player.skip(1),
                    key: const Key('next'),
                    size: 34,
                  ),
                  if (low && !quickOnRail) loop,
                  if (low && safeWidth >= 560)
                    ActionIcon(
                      LucideIcons.moon,
                      s.sleep,
                      () => onTool(PlayerTool.sleep),
                      active: player.deadline != null,
                      size: 20,
                    ),
                  if (low && safeWidth >= 348) lock,
                  ActionIcon(
                    landscape ? LucideIcons.shrink : LucideIcons.expand,
                    landscape ? s.rotateTall : s.rotateWide,
                    onRotate,
                    key: const Key('rotate'),
                    size: 22,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return LayoutBuilder(
      builder: (context, box) {
        final low = box.maxHeight < 475;
        final landscape = box.maxWidth > box.maxHeight;
        final safeWidth =
            box.maxWidth - MediaQuery.paddingOf(context).horizontal;
        return Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB5000000),
                      Color(0x16000000),
                      Color(0x00000000),
                      Color(0x24000000),
                      Color(0xDA000000),
                    ],
                    stops: [0, .22, .46, .68, 1],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.topCenter,
                    child: _topBar(context, low, low && safeWidth < 348),
                  ),
                  if (zoom > 1.005 ||
                      player.deadline != null ||
                      player.section != null ||
                      player.pendingMark != null)
                    Positioned(
                      top: low ? 48 : 68,
                      left: 16,
                      right: 16,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (zoom > 1.005)
                            _ToolChip(
                              LucideIcons.zoomOut,
                              '${zoom.toStringAsFixed(1)}×',
                              s.resetZoom,
                              resetZoom,
                            ),
                          if (player.deadline != null)
                            _ToolChip(
                              LucideIcons.moon,
                              timeLabel(player.secondsLeft * 1000),
                              s.sleep,
                              () => onTool(PlayerTool.sleep),
                            ),
                          if (player.pendingMark case final mark?)
                            _ToolChip(
                              LucideIcons.x,
                              '${mark.point.name.toUpperCase()} ${timeLabel(mark.ms, tenths: true)}',
                              s.abRemove,
                              () => onMark(null),
                              key: const Key('clear-mark'),
                            ),
                          if (player.section != null)
                            _ToolChip(
                              LucideIcons.repeat,
                              'A–B',
                              s.abRepeat,
                              () => onTool(PlayerTool.section),
                            ),
                        ],
                      ),
                    ),
                  _bottomBar(context, low, landscape, safeWidth),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

final class _ToolChip extends StatelessWidget {
  const _ToolChip(this.icon, this.label, this.hint, this.press, {super.key});
  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback press;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: hint,
    value: hint == label ? null : label,
    excludeSemantics: true,
    onTap: press,
    child: Tooltip(
      message: hint,
      child: Material(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: press,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

final class UnavailableVideo extends StatelessWidget {
  const UnavailableVideo(this.player, {this.onDiagnostics, super.key});
  final PlayerSession player;
  final VoidCallback? onDiagnostics;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final cloud = player.problem == MediaProblem.cloud;
    final message = switch (player.problem) {
      MediaProblem.cloud => s.cloudBody,
      MediaProblem.storage => s.problemStorage,
      _ => switch (player.frame.failure) {
        FeedFailure.corrupt => s.problemDamage,
        FeedFailure.unsupported ||
        FeedFailure.decoder ||
        FeedFailure.decoderLost ||
        FeedFailure.overloaded => s.problemCodec,
        FeedFailure.memoryPressure => s.problemMemory,
        FeedFailure.storage => s.problemStorage,
        FeedFailure.thermal => s.problemHeat,
        _ => s.problemSource,
      },
    };
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final low = box.maxHeight < 480;
          return Padding(
            padding: EdgeInsets.fromLTRB(24, low ? 50 : 80, 24, low ? 98 : 166),
            child: Center(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!low) ...[
                        Icon(
                          cloud
                              ? LucideIcons.cloudDownload
                              : LucideIcons.circleAlert,
                          size: 40,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        cloud ? s.cloudTitle : s.videoUnavailable,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.secondaryText),
                      ),
                      const SizedBox(height: 16),
                      AppButton.primary(
                        label: cloud ? s.cloudPlay : s.retry,
                        onPressed: player.playPause,
                      ),
                      if (player.diagnostics != null &&
                          onDiagnostics != null) ...[
                        const SizedBox(height: 8),
                        AppButton.outline(
                          label: s.playbackDiagnostics,
                          icon: LucideIcons.bug,
                          onPressed: onDiagnostics,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

final class PipPlaceholder extends StatelessWidget {
  const PipPlaceholder(this.player, {super.key});
  final PlayerSession player;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final short = MediaQuery.sizeOf(context).height < 480;
    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: short ? 540 : 350),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.pictureInPicture2,
                    size: short ? 32 : 50,
                    color: AppColors.primary,
                  ),
                  SizedBox(height: short ? 10 : 20),
                  Text(
                    player.video.title,
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: short ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.pipPlaying,
                    style: const TextStyle(color: AppColors.secondaryText),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  AppButton.primary(
                    key: const Key('return-from-pip'),
                    label: strings.pipReturn,
                    icon: LucideIcons.maximize,
                    onPressed: player.feed.exitPictureInPicture,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
