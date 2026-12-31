import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:feed_video_compat/feed_video_compat.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../app/di/service_locator.dart';
import '../../../../app/localization/strings.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/media/app_image_source.dart';
import '../../../../core/time_label.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../../../core/widgets/orientation_host.dart';
import '../../../library/domain/local_video.dart';
import '../../../library/presentation/widgets/library_tools.dart';
import '../../../library/presentation/widgets/video_tiles.dart';
import '../../domain/playback_rules.dart';
import '../level_controller.dart';
import '../player_session.dart';
import '../widgets/hold_speed_badge.dart';
import '../widgets/level_feedback.dart';
import '../widgets/playback_diagnostics_sheet.dart';
import '../widgets/playback_times.dart';
import '../widgets/player_chrome.dart';
import '../widgets/player_tools.dart';
import '../widgets/time_entry.dart';
import '../widgets/video_gestures.dart';

@RoutePage()
final class PlayerPage extends StatefulWidget {
  const PlayerPage({required this.queue, this.restart = false, super.key});

  final VideoQueue queue;
  final bool restart;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

final class _PlayerPageState extends State<PlayerPage> {
  late final PlayerSession player;
  final _levels = LevelController();
  late final LocalVideoCompatibility _compatibility;
  late OrientationHostState _host;
  FeedPlayerController get feed => player.feed;
  Timer? _hideTimer, _noteTimer, _previewTimer;
  bool _visible = true;
  bool _locked = false;
  bool _fill = false;
  bool _awake = false;
  bool _dialog = false;
  bool _leaving = false;
  bool _wasPlaying = false;
  bool _lastPip = false;
  int _lastEntry = -1;
  int _announced = -1;
  int _previewId = 0;
  int? _target;
  Uint8List? _preview;
  String? _note;
  int _noteSide = 0;
  int _jumpMs = 0;
  ViewTransform _transform = const ViewTransform();

  @override
  void initState() {
    super.initState();
    final preferences = getIt<PlaybackPreferences>();
    _compatibility = LocalVideoCompatibility.movie(
      allowSoftwareVideo: preferences.allowSoftwareVideo,
      replayCache: getIt<MovieReplayCache>(),
    );
    player = PlayerSession(
      queue: widget.queue,
      restart: widget.restart,
      library: getIt<VideoLibrary>(),
      history: getIt<ViewingHistory>(),
      preferences: preferences,
      feed: FeedPlayerController(
        videos: const [],
        loop: false,
        mode: FeedPlaybackMode.movie,
        collectDiagnostics: true,
        compatibility: _compatibility,
      ),
    );
    unawaited(player.start());
    _lastEntry = player.generation;
    player.addListener(_update);
    _levels.addListener(_supersedeNote);
    unawaited(_systemBars(true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host = OrientationHost.of(context);
  }

  Future<void> _systemBars(bool immersive) async {
    try {
      await SystemChrome.setEnabledSystemUIMode(
        immersive ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    } on PlatformException {
      /* Edge-to-edge remains usable. */
    }
  }

  Future<void> _stayAwake(bool value) async {
    if (_awake == value) return;
    _awake = value;
    try {
      await WakelockPlus.toggle(enable: value);
    } on Object {
      if (mounted) _awake = false;
    }
  }

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    player.leave();
    _levels.release();
    _hideTimer?.cancel();
    _noteTimer?.cancel();
    _previewTimer?.cancel();
    unawaited(_stayAwake(false));
    unawaited(_systemBars(false));
    final host = _host;
    if (host.requested != null || _lastPip) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!host.mounted) return;
        host.setFloating(false);
        host.setDirection(null);
      });
    }
  }

  @override
  void dispose() {
    _leave();
    player.removeListener(_update);
    _levels.removeListener(_supersedeNote);
    _levels.dispose();
    if (player.ready &&
        player.frame.usedAlternative &&
        !feed.isStreamingMovie) {
      final source = _currentSource;
      if (source != null && !source.pathSegments.contains('luma-session')) {
        _compatibility.keepForReplay(source);
      }
    }
    player.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted || _leaving) return;
    final pip = feed.isInPictureInPicture;
    if (!player.foreground || pip || player.failed || player.stopped) {
      player.cancelMarkRead();
      _levels.release();
    }
    unawaited(_stayAwake(player.foreground && player.intended && !pip));
    if (_lastEntry != player.generation) {
      _lastEntry = player.generation;
      _levels.cancel();
      _target = null;
      _preview = null;
      _previewId++;
      _previewTimer?.cancel();
      _transform = const ViewTransform();
      _note = null;
      _visible = true;
    }
    if (player.takeSleepNotice()) {
      _visible = true;
      _message(context.strings.sleepDone);
    }
    if (player.takeWriteNotice()) _message(context.strings.saveWarning);
    if (player.takePreferenceNotice()) {
      _message(context.strings.playbackSaveWarning);
    }
    if (player.ready && _announced != player.generation) {
      _announced = player.generation;
      if (player.resumedAt > 0) {
        _message(context.strings.resumed(watchTimeLabel(player.resumedAt)));
      } else if (player.missedResume > 0) {
        _message(
          context.strings.resumeUnavailable(
            watchTimeLabel(player.missedResume),
          ),
        );
      }
    }
    if (_lastPip != pip) _host.setFloating(pip);
    if (_lastPip && !pip) {
      _visible = true;
      unawaited(_systemBars(true));
      _rearm();
    }
    _lastPip = pip;
    final running = player.frame.isPlaying && player.intended;
    if (running != _wasPlaying ||
        player.failed ||
        player.stopped ||
        player.ended) {
      _wasPlaying = running;
      if (!player.intended && !pip) _visible = true;
      _rearm();
    }
    setState(() {});
  }

  void _rearm() {
    _hideTimer?.cancel();
    if (!_visible ||
        _dialog ||
        _target != null ||
        (!_locked &&
            (player.pendingMark != null ||
                !player.intended ||
                !player.frame.isPlaying)) ||
        MediaQuery.maybeOf(context)?.accessibleNavigation == true) {
      return;
    }
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_leaving && !_dialog && _target == null) {
        setState(() => _visible = false);
      }
    });
  }

  void _supersedeNote() {
    if (!mounted || _leaving || _levels.value == null || _note == null) return;
    _noteTimer?.cancel();
    setState(() => _note = null);
  }

  void _message(String message, {int side = 0}) {
    if (!mounted || _leaving) return;
    _levels.cancel();
    _noteTimer?.cancel();
    setState(() {
      _note = message;
      _noteSide = side;
    });
    _noteTimer = Timer(Duration(milliseconds: side == 0 ? 1750 : 730), () {
      if (mounted && !_leaving) setState(() => _note = null);
    });
  }

  void _toggleScreen() {
    if (player.failed) return;
    setState(() => _visible = !_visible);
    _rearm();
  }

  void _lock() {
    player.cancelMarkRead();
    _levels.cancel();
    _hideTimer?.cancel();
    setState(() {
      _locked = !_locked;
      _visible = true;
    });
    _message(_locked ? context.strings.locked : context.strings.unlocked);
    _rearm();
  }

  void _rotate() {
    _levels.cancel();
    final current = MediaQuery.orientationOf(context);
    _host.setDirection(
      current == Orientation.portrait
          ? Orientation.landscape
          : Orientation.portrait,
    );
    setState(() => _transform = const ViewTransform());
    _rearm();
  }

  void _doubleSeek(int steps) {
    player.diagnostics?.action(PlaybackAction.doubleTap);
    if (!player.canSeek || _locked) return;
    final direction = steps.sign;
    final before = player.positionMs;
    player.seek(before + direction * 5000);
    if (steps.abs() == 1) _jumpMs = 0;
    _jumpMs += (player.positionMs - before).abs();
    final seconds = _jumpMs % 1000 == 0
        ? '${_jumpMs ~/ 1000}'
        : (_jumpMs / 1000).toStringAsFixed(1);
    _message('${direction < 0 ? '−' : '+'}$seconds s', side: direction);
    _rearm();
  }

  void _hold(bool start) {
    if (start && !_locked) {
      _hideTimer?.cancel();
      _levels.cancel();
      _noteTimer?.cancel();
      _note = null;
      player.beginHold();
    } else {
      player.endHold();
      if (player.speedLocked) setState(() => _visible = false);
      _rearm();
    }
  }

  void _scrub(int? value, bool commit) {
    if (_locked) return;
    _hideTimer?.cancel();
    if (commit || value == null || !player.canSeek) {
      final seekValue = value ?? _target;
      _previewId++;
      _previewTimer?.cancel();
      setState(() {
        _target = null;
        _preview = null;
      });
      if (commit && seekValue != null) player.seek(seekValue);
      _rearm();
      return;
    }
    _levels.cancel();
    setState(() => _target = value);
    if (_previewTimer?.isActive == true) return;
    _previewTimer = Timer(const Duration(milliseconds: 125), () async {
      final target = _target;
      if (!mounted || target == null) return;
      final ticket = ++_previewId;
      final bytes = await feed.thumbnailAt(
        Duration(milliseconds: target),
        maxSize: 320,
      );
      if (mounted &&
          !_leaving &&
          ticket == _previewId &&
          _target != null &&
          bytes != null) {
        setState(() => _preview = bytes);
      }
    });
  }

  Future<void> _mark(SectionPoint? point) async {
    if (_dialog || _leaving || _locked || _target != null) return;
    final s = context.strings;
    _hideTimer?.cancel();
    if (point == null) {
      player.setSection(null);
      _message(s.abCleared);
    } else {
      final outcome = await player.markPoint(point);
      if (!mounted || _leaving || _locked || _dialog) return;
      switch (outcome) {
        case MarkOutcome.pending:
          final mark = player.pendingMark;
          if (mark == null) break;
          final hint = point == SectionPoint.a ? s.abWaitB : s.abWaitA;
          _message(
            '${point.name.toUpperCase()} ${timeLabel(mark.ms, tenths: true)}  ·  $hint',
          );
        case MarkOutcome.looping:
          final range = player.section;
          if (range == null) break;
          _message(
            s.abActive(
              '${timeLabel(range.startMs, tenths: true)} – ${timeLabel(range.endMs, tenths: true)}',
            ),
          );
        case MarkOutcome.invalid:
          _message(s.abGap);
        case MarkOutcome.cancelled:
          break;
      }
    }
    _rearm();
  }

  Future<void> _tools([PlayerTool? choice]) async {
    if (_dialog || _leaving || _locked) return;
    _dialog = true;
    player.cancelMarkRead();
    _hideTimer?.cancel();
    final id = player.generation;
    final s = context.strings;
    try {
      final selected =
          choice ??
          await playbackTools(
            context,
            player,
            lockedDirection: _host.requested != null,
            fill: _fill,
          );
      if (!mounted || selected == null || _leaving) return;
      switch (selected) {
        case PlayerTool.diagnostics:
          final report = player.diagnostics;
          if (report != null && id == player.generation) {
            await showPlaybackDiagnostics(context, report);
          }
        case PlayerTool.softwareVideo:
          final enabled = !player.preferences.allowSoftwareVideo;
          _compatibility.allowSoftwareVideo = enabled;
          try {
            await player.preferences.setSoftwareVideo(enabled);
          } on Object {
            if (mounted && !_leaving) _message(s.playbackSaveWarning);
          }
        case PlayerTool.stop:
          player.stop();
        case PlayerTool.lock:
          _lock();
        case PlayerTool.pip:
          final supported = await feed.isPictureInPictureSupported();
          if (!mounted || id != player.generation || _leaving) return;
          if (!supported || !await feed.enterPictureInPicture()) {
            if (mounted && id == player.generation) _message(s.noPip);
          }
        case PlayerTool.jump:
          player.diagnostics?.action(PlaybackAction.jump);
          await jumpToTime(context, player);
        case PlayerTool.sleep:
          await sleepTools(context, player);
        case PlayerTool.section:
          if (!player.canMark) {
            _message(s.notSupported);
          } else {
            await sectionTools(context, player);
          }
        case PlayerTool.speed:
          await speedTools(context, player);
        case PlayerTool.repeat:
          await repeatTools(context, player);
        case PlayerTool.queue:
          await queueTools(context, player);
        case PlayerTool.tracks:
          if (!await trackTools(context, player)) _message(s.notSupported);
        case PlayerTool.guide:
          await gestureGuide(context);
        case PlayerTool.details:
          await showVideoDetails(context, player.video, player.watch);
        case PlayerTool.orientation:
          final lock = _host.requested == null;
          _host.setDirection(lock ? MediaQuery.orientationOf(context) : null);
          _message(lock ? s.lockDirection : s.autoRotate);
        case PlayerTool.fit:
          setState(() {
            _fill = !_fill;
            _transform = const ViewTransform();
          });
          _message(_fill ? s.fill : s.fit);
        case PlayerTool.background:
          if (id != player.generation) return;
          final enable = !feed.backgroundAudioEnabled;
          if (enable && player.frame.audioSelected == false) {
            _message(s.noAudio);
          } else {
            final accepted = await feed.setBackgroundAudio(enable);
            if (!mounted || id != player.generation) return;
            _message(
              accepted
                  ? enable
                        ? s.backgroundOn
                        : s.backgroundOff
                  : s.backgroundUnavailable,
            );
          }
      }
    } finally {
      _dialog = false;
      if (mounted && !_leaving) _rearm();
    }
  }

  Uri? get _currentSource =>
      feed.videos.where((v) => v.id == player.video.id).firstOrNull?.uri;

  String? _quality() {
    if (player.frame.audioUnsupported && player.frame.audioSelected != true) {
      return context.strings.unsupportedSound;
    }
    if (!player.frame.usedAlternative) return null;
    final s = context.strings;
    if (feed.isStreamingSoftware) return s.reducedPlayback;
    if (feed.isStreamingAudio) return s.compatibleAudio;
    if (feed.isStreamingMovie) return s.remux;
    final path = _currentSource;
    final copy = path == null ? null : _compatibility.peek(path);
    if (copy == null) return s.compatibility;
    return _compatibility.isRemuxed(copy) ? s.remux : s.smallCopy;
  }

  Widget _poster(LocalVideo video) {
    if (player.stopped) {
      return VideoPoster(
        key: ValueKey(video.cacheKey),
        video: video,
        library: player.library,
        large: true,
      );
    }
    // Reuse the tile or Continue watching cover. Extracting a fresh still
    // here competes with the player's first frame, especially on long files.
    final cover = player.library.cachedThumbnail(video);
    if (cover == null) return const SizedBox.expand();
    return ExcludeSemantics(
      child: AppImage(
        key: ValueKey(video.cacheKey),
        source: AppImageSource.memory(cover),
        width: double.infinity,
        height: double.infinity,
        loading: const SizedBox.expand(),
        fallback: const SizedBox.expand(),
      ),
    );
  }

  Widget _picture(Size viewport, Size picture, ViewTransform change) {
    final video = player.video;
    if (player.failed) return const SizedBox.shrink();
    final poster = player.ready ? const SizedBox.expand() : _poster(video);
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        minWidth: picture.width,
        maxWidth: picture.width,
        minHeight: picture.height,
        maxHeight: picture.height,
        child: Transform.translate(
          offset: change.offset,
          child: Transform.scale(
            scale: change.scale,
            child: player.stopped || player.opening
                ? poster
                : NativeVideoSurface(
                    controller: feed,
                    videoId: video.id,
                    fit: BoxFit.contain,
                    placeholder: poster,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _captions(bool low) => IgnorePointer(
    child: SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            0,
            12,
            player.holding || (player.speedLocked && (!_visible || _locked))
                ? 60
                : _visible && !_locked
                ? (low ? 109 : 178)
                : 23,
          ),
          child: ValueListenableBuilder<String>(
            valueListenable: feed.caption,
            builder: (_, text, child) {
              if (text.isEmpty) return const SizedBox.shrink();
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                color: const Color(0xB8000000),
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: 1.22,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _feedback(Size size) {
    final target = _target;
    final low = size.height < 450;
    final note = _note;
    if (target != null) {
      final diff = target - player.positionMs;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_preview case final data? when !low)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppImage(
                    source: AppImageSource.memory(data),
                    width: 154,
                    height: 86,
                    fallback: const SizedBox.shrink(),
                    loading: const SizedBox.shrink(),
                  ),
                ),
              ),
            _FeedbackPill(
              '${timeLabel(target)}    ${diff < 0 ? '−' : '+'}${timeLabel(diff.abs())}',
            ),
          ],
        ),
      );
    }
    if (player.loading &&
        !player.failed &&
        (!player.ready || !_visible || _locked || size.height < 270)) {
      return ValueListenableBuilder<FeedPreparation?>(
        valueListenable: feed.preparation,
        builder: (context, value, _) =>
            _Preparation(value, compact: size.height < 310),
      );
    }
    if (note == null) return const SizedBox.shrink();
    return Align(
      alignment: _noteSide == 0
          ? Alignment(0, low ? -.53 : -.36)
          : Alignment(.68 * _noteSide, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: _FeedbackPill(
          note,
          icon: _noteSide == 0
              ? null
              : _noteSide < 0
              ? LucideIcons.rewind
              : LucideIcons.fastForward,
        ),
      ),
    );
  }

  Widget _lockedControls(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: ActionIcon(
          LucideIcons.lockKeyhole,
          context.strings.screenUnlock,
          _lock,
          filled: true,
          active: true,
          key: const Key('unlock-controls'),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pip = feed.isInPictureInPicture;
    final controls = (_visible || player.failed) && !player.holding;
    return PopScope(
      canPop: !_locked && !pip,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _leave();
        } else if (pip) {
          unawaited(feed.exitPictureInPicture());
        } else if (_locked) {
          setState(() => _visible = true);
          _rearm();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          resizeToAvoidBottomInset: false,
          // AVKit owns a separate floating surface. Android uses the
          // activity itself for PiP and needs the texture in this view.
          body: pip && defaultTargetPlatform == TargetPlatform.iOS
              ? PipPlaceholder(player)
              : LayoutBuilder(
                  builder: (context, box) {
                    final viewport = box.biggest;
                    final metadata = player.video;
                    final aspect = player.frame.hasFrame
                        ? player.frame.aspectRatio
                        : metadata.width > 0 && metadata.height > 0
                        ? metadata.width / metadata.height
                        : 16 / 9;
                    final picture = ViewTransform.sizeOfVideo(
                      viewport,
                      aspect,
                      _fill && !pip,
                    );
                    final chrome = PlayerChrome(
                      player: player,
                      onBack: () => context.router.maybePop(),
                      onMenu: () => _tools(),
                      onTool: _tools,
                      onMark: _mark,
                      onRotate: _rotate,
                      onScrub: _scrub,
                      scrubTarget: _target,
                      zoom: _transform.scale,
                      resetZoom: () =>
                          setState(() => _transform = const ViewTransform()),
                      quality: _quality(),
                    );
                    final fade = MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 170);
                    final change = pip
                        ? const ViewTransform()
                        : _transform.bounded(viewport, picture);
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        IgnorePointer(
                          child: _picture(viewport, picture, change),
                        ),
                        if (!pip) ...[
                          VideoGestures(
                            key: ValueKey(player.generation),
                            player: player,
                            locked: _locked,
                            levels: _levels,
                            picture: picture,
                            transform: change,
                            onTap: _toggleScreen,
                            onDoubleSeek: _doubleSeek,
                            onHolding: _hold,
                            onScrub: _scrub,
                            child: IgnorePointer(
                              ignoring: !controls || _locked,
                              child: AnimatedOpacity(
                                opacity: controls && !_locked ? 1 : 0,
                                duration: fade,
                                child: chrome.centerButton(context, viewport),
                              ),
                            ),
                            onTransform: (newValue) {
                              setState(() => _transform = newValue);
                              _rearm();
                            },
                          ),
                          _captions(viewport.height < 475),
                          IgnorePointer(
                            ignoring: !controls,
                            child: AnimatedOpacity(
                              opacity: controls ? 1 : 0,
                              duration: fade,
                              child: _locked
                                  ? _lockedControls(context)
                                  : Listener(
                                      onPointerDown: (_) =>
                                          _hideTimer?.cancel(),
                                      onPointerUp: (_) => _rearm(),
                                      onPointerCancel: (_) => _rearm(),
                                      child: chrome,
                                    ),
                            ),
                          ),
                          if (player.failed && !_locked)
                            UnavailableVideo(
                              player,
                              onDiagnostics: () =>
                                  _tools(PlayerTool.diagnostics),
                            ),
                          IgnorePointer(child: _feedback(viewport)),
                          if (player.holding || player.speedLocked)
                            IgnorePointer(
                              child: HoldSpeedBadge(
                                speed: feed.speed,
                                expanded: player.holding,
                                locked: player.speedLocked,
                                controls: controls && !_locked,
                              ),
                            ),
                          LevelIndicator(_levels),
                        ],
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

final class _Preparation extends StatelessWidget {
  const _Preparation(this.task, {required this.compact});

  final FeedPreparation? task;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final status = switch (task?.stage) {
      FeedPreparationStage.inspecting => s.checkMovie,
      FeedPreparationStage.repackaging => s.repackMovie,
      FeedPreparationStage.convertingAudio => s.repairSound,
      FeedPreparationStage.convertingVideo => s.prepareMovieCopy,
      null => s.preparing,
    };
    final progress = task?.fraction;
    if (task == null || compact) {
      return Center(
        child: SizedBox.square(
          dimension: 32,
          child: CircularProgressIndicator(
            value: progress,
            semanticsLabel: status,
            strokeWidth: 2.6,
          ),
        ),
      );
    }
    return Align(
      alignment: const Alignment(0, -.14),
      child: Container(
        key: const Key('preparing-movie'),
        margin: const EdgeInsets.symmetric(horizontal: 24),
        constraints: const BoxConstraints(maxWidth: 310),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xEF171B20),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (progress != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '${(progress * 100).floor()}%',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              borderRadius: BorderRadius.circular(3),
              color: AppColors.primary,
              backgroundColor: Colors.white12,
              semanticsLabel: status,
            ),
          ],
        ),
      ),
    );
  }
}

final class _FeedbackPill extends StatelessWidget {
  const _FeedbackPill(this.label, {this.icon});
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xD323272E),
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: AppColors.primary, size: 17),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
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
