import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Let the OS rotate first. Large-window environments may decline rotation.
/// In that case rotate the entire Flutter viewport, including popup controls.
final class OrientationHost extends StatefulWidget {
  const OrientationHost({required this.child, super.key});
  final Widget child;

  static OrientationHostState of(BuildContext context) =>
      context.findAncestorStateOfType<OrientationHostState>()!;

  @override
  State<OrientationHost> createState() => OrientationHostState();
}

final class OrientationHostState extends State<OrientationHost> {
  Orientation? requested;
  Timer? _wait;
  bool _fallback = false;
  bool _floating = false;

  // Android resizes this Flutter view into a PiP window with the movie's
  // own aspect ratio. A pinned phone orientation must not rotate that window.
  void setFloating(bool value) {
    if (mounted && value != _floating) setState(() => _floating = value);
  }

  void setDirection(Orientation? target) {
    if (!mounted) return;
    _wait?.cancel();
    requested = target;
    final current = MediaQuery.orientationOf(context);
    setState(() => _fallback = current == target);
    unawaited(_prefer(target));
    if (target != null && !_fallback) {
      _wait = Timer(const Duration(milliseconds: 660), () {
        if (mounted && requested == target) setState(() => _fallback = true);
      });
    }
  }

  Future<void> _prefer(Orientation? target) async {
    try {
      await SystemChrome.setPreferredOrientations(switch (target) {
        Orientation.portrait => [DeviceOrientation.portraitUp],
        Orientation.landscape => [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
        null => [],
      });
    } on PlatformException {
      /* The Flutter viewport remains available. */
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final turn =
        _floating ||
            !_fallback ||
            requested == null ||
            media.orientation == requested
        ? 0
        : requested == Orientation.landscape
        ? 1
        : 3;
    EdgeInsets rotated(EdgeInsets p) => turn == 1
        ? EdgeInsets.fromLTRB(p.top, p.right, p.bottom, p.left)
        : EdgeInsets.fromLTRB(p.bottom, p.left, p.top, p.right);
    return RotatedBox(
      quarterTurns: turn,
      child: MediaQuery(
        data: turn == 0
            ? media
            : media.copyWith(
                size: media.size.flipped,
                padding: rotated(media.padding),
                viewInsets: rotated(media.viewInsets),
                viewPadding: rotated(media.viewPadding),
                systemGestureInsets: rotated(media.systemGestureInsets),
              ),
        child: widget.child,
      ),
    );
  }
}
