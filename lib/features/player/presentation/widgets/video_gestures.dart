import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../app/localization/strings.dart';
import '../../data/device_levels.dart';
import '../../domain/playback_rules.dart';
import '../level_controller.dart';
import '../player_session.dart';

/// The media aspect ratio is oriented by the native surface before scaling.
@immutable
final class ViewTransform {
  const ViewTransform([this.scale = 1, this.offset = Offset.zero]);
  final double scale;
  final Offset offset;

  static Size sizeOfVideo(Size viewport, double aspect, bool fill) {
    if (aspect <= 0 || !aspect.isFinite || viewport.isEmpty) return viewport;
    final w = viewport.width / aspect;
    final h = viewport.height;
    return Size(aspect, 1) * (fill ? math.max(w, h) : math.min(w, h));
  }

  ViewTransform bounded(Size viewport, Size picture) {
    final x = math.max(0.0, (picture.width * scale - viewport.width) / 2);
    final y = math.max(0.0, (picture.height * scale - viewport.height) / 2);
    return ViewTransform(
      scale,
      Offset(offset.dx.clamp(-x, x), offset.dy.clamp(-y, y)),
    );
  }

  ViewTransform zoom({
    required Offset start,
    required Offset focal,
    required double factor,
    required Size viewport,
    required Size picture,
  }) {
    final newScale = (scale * factor).clamp(1.0, 5.0);
    final center = viewport.center(Offset.zero);
    final displacement =
        focal - center - (start - center - offset) * (newScale / scale);
    return ViewTransform(newScale, displacement).bounded(viewport, picture);
  }
}

final class VideoGestures extends StatefulWidget {
  const VideoGestures({
    required this.player,
    required this.levels,
    required this.locked,
    required this.onTap,
    required this.child,
    required this.onDoubleSeek,
    required this.onHolding,
    required this.onScrub,
    required this.onTransform,
    required this.transform,
    required this.picture,
    super.key,
  });
  final PlayerSession player;
  final LevelController levels;
  final bool locked;
  final VoidCallback onTap;
  final Widget child;

  /// Signed number of five-second steps in the current run of quick taps.
  final ValueChanged<int> onDoubleSeek;
  final ValueChanged<bool> onHolding;
  final void Function(int? target, bool commit) onScrub;
  final ValueChanged<ViewTransform> onTransform;
  final ViewTransform transform;
  final Size picture;

  @override
  State<VideoGestures> createState() => _VideoGesturesState();
}

final class _VideoGesturesState extends State<VideoGestures> {
  Offset _down = Offset.zero;
  Offset? _pinchOrigin;
  ViewTransform _initial = const ViewTransform();
  double _initialScale = 1;
  int _start = 0;
  int? _target;
  DeviceLevel? _level;
  int _generation = -1;
  Timer? _tapWindow;
  Offset? _previousTap;
  int _tapCount = 0;
  Offset _holdAnchor = Offset.zero;
  bool _lockToggled = false;
  bool _holding = false;
  bool _wasMulti = false;
  int _fingers = 0;
  int _peakFingers = 0;

  void _resetTaps() {
    _tapWindow?.cancel();
    _previousTap = null;
    _tapCount = 0;
  }

  @override
  void dispose() {
    _resetTaps();
    super.dispose();
  }

  @override
  void didUpdateWidget(VideoGestures oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locked != widget.locked ||
        oldWidget.player != widget.player ||
        !widget.player.foreground) {
      _resetTaps();
    }
  }

  // Only a single picture tap waits. Once a pair is recognized, every
  // additional nearby tap advances one step immediately, even before the
  // previous seek has returned a picture.
  void _tap(Offset at, double width) {
    if (_peakFingers > 1 || _holding) return;
    if (widget.locked || !widget.player.canSeek) {
      if (_tapCount < 2) widget.onTap();
      _resetTaps();
      return;
    }
    if (!_current) return;
    final left = at.dx < width / 2;
    final previous = _previousTap;
    if (previous != null &&
        ((previous.dx < width / 2) != left ||
            (at - previous).distance > kDoubleTapSlop)) {
      _resetTaps();
    }
    _previousTap = at;
    _tapWindow?.cancel();
    _tapCount++;
    if (_tapCount >= 2) widget.onDoubleSeek((left ? -1 : 1) * (_tapCount - 1));
    _tapWindow = Timer(kDoubleTapTimeout, () {
      final single = _tapCount == 1;
      _resetTaps();
      if (single && mounted && _current && _fingers == 0) widget.onTap();
    });
  }

  void _pointerDown(PointerDownEvent event) {
    _fingers++;
    if (_fingers == 1) {
      _peakFingers = 1;
      _down = event.localPosition;
      _start = widget.player.positionMs;
      _level = null;
      _target = null;
      _wasMulti = false;
      _pinchOrigin = null;
      _generation = widget.player.generation;
    } else {
      _peakFingers = math.max(_peakFingers, _fingers);
      _wasMulti = true;
      _resetTaps();
      _cancelDrag();
      _release(cancel: true);
    }
  }

  void _cancelDrag() {
    if (_level != null) widget.levels.cancel();
    _level = null;
    if (_target != null) widget.onScrub(null, false);
    _target = null;
  }

  void _release({bool cancel = false}) {
    if (!_holding) return;
    _holding = false;
    if (!widget.player.active || widget.player.generation != _generation) {
      return;
    }
    if (cancel) widget.player.endHold(cancel: true);
    widget.onHolding(false);
  }

  void _moveHold(LongPressMoveUpdateDetails details) {
    final player = widget.player;
    if (!_holding ||
        !_current ||
        _wasMulti ||
        !player.holding ||
        _lockToggled) {
      return;
    }
    final delta = details.localPosition - _holdAnchor;
    if (delta.dy >= 48 && delta.dy > delta.dx.abs()) {
      _lockToggled = true;
      player.toggleSpeedLock();
      return;
    }
    const step = 32.0;
    final steps = (delta.dx / step).truncate();
    if (steps == 0 || delta.dx.abs() < delta.dy.abs()) return;
    final index = holdSpeeds.indexOf(player.feed.speed);
    final next = (index + steps).clamp(0, holdSpeeds.length - 1);
    player.changeHoldSpeed(holdSpeeds[next]);
    // Consume complete steps so reversing direction works without retracing
    // a long swipe. The next downward movement locks this selected rate.
    _holdAnchor = Offset(
      _holdAnchor.dx + steps * step,
      details.localPosition.dy,
    );
  }

  bool get _current =>
      !widget.locked &&
      widget.player.active &&
      widget.player.foreground &&
      !widget.player.feed.isInPictureInPicture &&
      widget.player.generation == _generation;

  void _update(ScaleUpdateDetails details, Size size) {
    if (!_current || _holding || !widget.player.ready) return;
    if (details.pointerCount >= 2) {
      _wasMulti = true;
      _cancelDrag();
      if (_pinchOrigin == null) {
        _pinchOrigin = details.localFocalPoint;
        _initial = widget.transform;
        _initialScale = details.scale == 0 ? 1 : details.scale;
      }
      widget.onTransform(
        _initial.zoom(
          start: _pinchOrigin!,
          focal: details.localFocalPoint,
          factor: details.scale / _initialScale,
          viewport: size,
          picture: widget.picture,
        ),
      );
      return;
    }
    if (_wasMulti || size.isEmpty) return;
    final diff = details.localFocalPoint - _down;
    // Decide once, using the side the gesture started on. A diagonal drift
    // cannot turn a seek into a volume change or swap the two sides.
    if (_target == null && _level == null) {
      final x = diff.dx.abs();
      final y = diff.dy.abs();
      if (y >= 12 && y >= 1.2 * x) {
        _level = _down.dx < size.width / 2
            ? DeviceLevel.brightness
            : DeviceLevel.volume;
      } else if (x < 12 || x < 1.2 * y) {
        return;
      }
    }
    if (_level case final level?) {
      widget.levels.move(level, -diff.dy / (size.height * .65));
      return;
    }
    if (_target == null) {
      widget.player.diagnostics?.action(PlaybackAction.swipe);
    }
    if (!widget.player.canSeek) return;
    _target = swipePosition(
      startMs: _start,
      durationMs: widget.player.durationMs,
      fraction: diff.dx / size.width,
      section: widget.player.section,
    );
    widget.onScrub(_target, false);
  }

  void _finish() {
    if (_current && !_wasMulti && _level != null) {
      widget.levels.end();
      _level = null;
    } else if (_current && !_wasMulti && _target != null) {
      widget.onScrub(_target, true);
    } else {
      _cancelDrag();
    }
    _target = null;
    _pinchOrigin = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final s = context.strings;
      return Listener(
        onPointerDown: _pointerDown,
        onPointerUp: (_) {
          _fingers = math.max(0, _fingers - 1);
          _release();
        },
        onPointerCancel: (_) {
          _fingers = math.max(0, _fingers - 1);
          _resetTaps();
          _release(cancel: true);
          _generation = -1;
          _cancelDrag();
        },
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: s.controls,
          button: true,
          onTap: widget.onTap,
          customSemanticsActions: widget.locked || !widget.player.canSeek
              ? null
              : {
                  CustomSemanticsAction(label: s.backFive): () =>
                      widget.onDoubleSeek(-1),
                  CustomSemanticsAction(label: s.forwardFive): () =>
                      widget.onDoubleSeek(1),
                },
          child: GestureDetector(
            key: const Key('gesture-plane'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onLongPressStart: widget.locked
                ? null
                : (details) {
                    if (!_current || _peakFingers > 1 || !widget.player.ready) {
                      return;
                    }
                    _resetTaps();
                    _holdAnchor = details.localPosition;
                    _lockToggled = false;
                    _holding = true;
                    widget.onHolding(true);
                  },
            onLongPressMoveUpdate: widget.locked ? null : _moveHold,
            onLongPressEnd: widget.locked ? null : (_) => _release(),
            onLongPressCancel: () => _release(cancel: true),
            onScaleStart: widget.locked
                ? null
                : (d) {
                    _resetTaps();
                    if (d.pointerCount >= 2) {
                      _initial = widget.transform;
                      _initialScale = 1;
                      _pinchOrigin = d.localFocalPoint;
                    }
                  },
            onScaleUpdate: widget.locked
                ? null
                : (d) => _update(d, box.biggest),
            onScaleEnd: widget.locked ? null : (_) => _finish(),
            // Keep the center control immediate and out of picture tap runs.
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (d) => _tap(d.localPosition, box.maxWidth),
                ),
                widget.child,
              ],
            ),
          ),
        ),
      );
    },
  );
}
