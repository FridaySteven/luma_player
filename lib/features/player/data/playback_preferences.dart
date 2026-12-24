import 'package:shared_preferences/shared_preferences.dart';

import '../domain/playback_rules.dart';

/// Shared by every player route. Publish the choice synchronously for an
/// immediate reopen, and commit in tap order even across route disposal.
final class LocalPlaybackPreferences implements PlaybackPreferences {
  LocalPlaybackPreferences(this._storage)
    : _software = _storage.get(_softwareKey) != false,
      _muted = _storage.get(_muteKey) == true,
      _repeat =
          QueueRepeat.values.asNameMap()[_storage.get(_modeKey)] ??
          QueueRepeat.off;

  static const _softwareKey = 'player.softwareVideo';
  bool _software;
  @override
  bool get allowSoftwareVideo => _software;
  @override
  Future<void> setSoftwareVideo(bool value) {
    _software = value;
    return _write(() => _storage.setBool(_softwareKey, value));
  }

  static const _muteKey = 'player.muted';
  static const _modeKey = 'player.repeat';
  final SharedPreferences _storage;
  bool _muted;
  QueueRepeat _repeat;
  Future<void> _tail = Future.value();

  @override
  bool get muted => _muted;
  @override
  QueueRepeat get repeat => _repeat;

  @override
  Future<void> setMuted(bool value) {
    _muted = value;
    return _write(() => _storage.setBool(_muteKey, value));
  }

  @override
  Future<void> setRepeat(QueueRepeat value) {
    _repeat = value;
    return _write(() => _storage.setString(_modeKey, value.name));
  }

  Future<void> _write(Future<bool> Function() write) {
    final result = _tail.then((_) async {
      if (!await write()) {
        throw StateError('Could not save playback preference');
      }
    });
    _tail = result.catchError((Object _) {});
    return result;
  }
}
