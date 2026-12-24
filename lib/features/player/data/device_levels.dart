import 'dart:async';

import 'package:flutter/services.dart';

enum DeviceLevel { brightness, volume }

/// Values are fractions of the available device range. A null result means
/// the output cannot be controlled, e.g. a fixed-volume audio route.
final class DeviceLevels {
  const DeviceLevels();
  static const _channel = MethodChannel('dev.nativevideo.luma/levels');

  Future<double?> read(DeviceLevel level) => _call('read', level);
  Future<double?> write(DeviceLevel level, double value) =>
      _call('write', level, value.clamp(0.0, 1.0));
  Future<void> restore() => _call('restore');

  Future<double?> _call(
    String method, [
    DeviceLevel? level,
    double? value,
  ]) async {
    try {
      final result = await _channel
          .invokeMethod<Object?>(method, {
            'level': ?level?.name,
            'value': ?value,
          })
          .timeout(const Duration(milliseconds: 600));
      if (result is! num || !result.isFinite) return null;
      return result.toDouble().clamp(0.0, 1.0);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } on TimeoutException {
      return null;
    }
  }
}
