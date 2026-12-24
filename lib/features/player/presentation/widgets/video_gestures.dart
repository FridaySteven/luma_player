import 'dart:math' as math;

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
  double _tapX = 0;
  bool _holding = false;
  bool _wasMulti = false;
  int _fingers = 0;
  int _peakFingers = 0;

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
      _cancelDrag();
      _release();
    }
  }

  void _cancelDrag() {
    if (_level != null) widget.levels.cancel();
    _level = null;
    if (_target != null) widget.onScrub(null, false);
    _target = null;
  }

  void _release() {
    if (!_holding) return;
    _holding = false;
    widget.onHolding(false);
  }

  bool get _current =>
      !widget.locked &&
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
          _generation = -1;
          _cancelDrag();
          _release();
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
                : (_) {
                    if (!_current || _peakFingers > 1 || !widget.player.ready) {
                      return;
                    }
                    _holding = true;
                    widget.onHolding(true);
                  },
            onLongPressEnd: widget.locked ? null : (_) => _release(),
            onLongPressCancel: _release,
            onScaleStart: widget.locked
                ? null
                : (d) {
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
            // A double-tap recognizer holds the first tap for its timeout.
            // Put picture taps behind the center control so its InkWell can
            // react on release. Keep drag, pinch and hold above both targets.
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {
                    if (_peakFingers <= 1) widget.onTap();
                  },
                  onDoubleTapDown: widget.locked
                      ? null
                      : (d) => _tapX = d.localPosition.dx,
                  onDoubleTap: widget.locked
                      ? null
                      : () {
                          if (_current && _peakFingers <= 1) {
                            widget.onDoubleSeek(
                              _tapX < box.maxWidth / 2 ? -1 : 1,
                            );
                          }
                        },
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
