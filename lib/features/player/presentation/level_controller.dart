import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/device_levels.dart';

typedef LevelFeedback = ({DeviceLevel level, double? value});

final class _Drag {
  _Drag(this.level);
  final DeviceLevel level;
  double? base;
  double? pending;
  double? lastTarget;
  bool ended = false;
  bool unavailable = false;
}

/// One read per gesture, then at most one outstanding write. The last position
/// still wins if the user's finger lifts before the first native reply.
final class LevelController extends ValueNotifier<LevelFeedback?> {
  LevelController() : super(null);

  final _device = const DeviceLevels();
  _Drag? _drag;
  Timer? _hide;
  bool _busy = false;
  bool _used = false;
  bool _disposed = false;

  void move(DeviceLevel level, double change) {
    if (_disposed || !change.isFinite) return;
    var drag = _drag;
    if (drag == null || drag.ended || drag.level != level) {
      _hide?.cancel();
      _drag = drag = _Drag(level);
      _used = true;
      value = null;
    }
    if (drag.unavailable) return;
    drag.pending = change;
    if (!_busy) unawaited(_flush());
  }

  Future<void> _flush() async {
    _busy = true;
    while (true) {
      final drag = _drag;
      if (drag == null || drag.pending == null) break;
      drag.base ??= await _device.read(drag.level);
      if (_drag != drag) continue;
      final delta = drag.pending!;
      drag.pending = null;
      final base = drag.base;
      double? applied;
      if (base != null) {
        final raw = base + delta;
        final lower = drag.level == DeviceLevel.brightness ? .01 : 0.0;
        final target = raw.clamp(lower, 1.0);
        // Forget motion beyond either end so reversing takes effect at once.
        // Keep fractions between the device's discrete volume steps.
        if (raw != target) drag.base = target - delta;
        if (drag.lastTarget == target) continue;
        drag.lastTarget = target;
        applied = await _device.write(drag.level, target);
      }
      if (_drag != drag) continue;
      if (applied == null) {
        drag.unavailable = true;
        drag.pending = null;
      }
      value = (level: drag.level, value: applied);
      if (drag.ended) _scheduleHide();
    }
    _busy = false;
  }

  void end() {
    final drag = _drag;
    if (drag == null || drag.ended) return;
    drag.ended = true;
    _scheduleHide();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(
      Duration(milliseconds: value?.value == null ? 1550 : 800),
      cancel,
    );
  }

  void cancel() {
    _hide?.cancel();
    _drag = null;
    if (!_disposed) value = null;
  }

  void release() {
    cancel();
    if (!_used) return;
    _used = false;
    unawaited(_device.restore());
  }

  @override
  void dispose() {
    _disposed = true;
    release();
    super.dispose();
  }
}
