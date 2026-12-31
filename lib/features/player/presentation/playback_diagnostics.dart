part of 'player_session.dart';

/// In-memory values for one opening only. Never serialize the queue, a video
/// identifier, source path, exception text, caption, or arbitrary file metadata.
final class PlaybackDiagnostics {
  PlaybackDiagnostics._(
    this._session,
    this._saved,
    this._requested,
    this._restart,
  );

  final PlayerSession _session;
  final WatchPoint? _saved;
  final int _requested;
  final bool _restart;
  final _clock = Stopwatch()..start();
  final _events = <String>[];
  final _samples = <String>[];
  int _sampleAt = -500;
  int? _firstPosition;
  int? _seekFrames;
  int? _seekMs;
  String? _state;
  String _write = 'none';
  String _resolved = 'pending';
  String _native = '';
  String? _lastAction;
  Future<String>? _headers;

  bool get current => _session.active && identical(_session.diagnostics, this);

  void _event(String text) {
    if (!current) return;
    if (_events.length == 14) _events.removeAt(0);
    _events.add('+${_clock.elapsedMilliseconds}ms $text');
  }

  void action(PlaybackAction action) {
    final value =
        '${action.name} allowed=${_session.canSeek} mark=${_session.canMark}';
    if (_lastAction == value && !_session.canSeek) return;
    _lastAction = value;
    _event(value);
  }

  void _seek(int target) {
    final frame = _session.frame;
    _seekFrames = frame.renderedFrames;
    _seekMs = target;
    _event(
      'seek sent from=${frame.position.inMilliseconds} target=$target frames=$_seekFrames',
    );
  }

  void _sample(FeedPlayback frame) {
    if (!current) return;
    final native = _session.feed.playbackDiagnostics;
    if (native.isNotEmpty) _native = native;
    final time = _clock.elapsedMilliseconds;
    final position = frame.position.inMilliseconds;
    if (frame.hasFrame) _firstPosition ??= position;
    if (_seekFrames case final before?
        when frame.hasFrame && frame.renderedFrames > before) {
      _event(
        'frame after seek target=$_seekMs clock=$position frames=${frame.renderedFrames}',
      );
      _seekFrames = null;
    }
    final state =
        '${frame.phase.name} seekable=${frame.isSeekable} '
        'duration=${frame.duration.inMilliseconds} picture=${frame.hasFrame}';
    if (_state != state) {
      _state = state;
      _event('$state at=$position');
    }
    if (time - _sampleAt < 500) return;
    _sampleAt = time;
    if (_samples.length == 6) _samples.removeAt(0);
    _samples.add('$time/$position/${frame.renderedFrames}');
  }

  /// Read a bounded set of structural headers only after an explicit request.
  Future<String> headers() {
    if (!current) return Future.value('selectionChanged');
    final path = _session._paths[_session.index];
    if (path == null || _resolved == 'pending') {
      return Future.value('sourceUnavailable');
    }
    return _headers ??= inspectRecordingHeaders(path);
  }

  String snapshot(String headers, {String version = 'unknown'}) {
    final p = _session;
    if (!current) return 'Playback selection changed';
    final v = p.video;
    final f = p.frame;
    final feed = p.feed;
    final category = v.imported
        ? 'import'
        : v.id.startsWith('view:')
        ? 'openWith'
        : 'library';
    final ext =
        const {
          'MP4',
          'M4V',
          'MOV',
          'MKV',
          'TS',
          'MTS',
          'M2TS',
          '3GP',
          'WEBM',
          'AVI',
          'FLV',
          'WMV',
          'MPG',
          'MPEG',
          'MXF',
          'RMVB',
        }.contains(v.extension)
        ? v.extension
        : 'other';
    final route = feed.isStreamingSoftware
        ? 'softwareVideo'
        : feed.isStreamingAudio
        ? 'audioReplacement'
        : feed.isStreamingMovie
        ? 'virtualMovie'
        : f.usedAlternative
        ? 'compatibilityCopy'
        : f.hasFrame
        ? 'original'
        : 'noPicture';
    final blocked = p.failed
        ? 'failed'
        : p.stopped
        ? 'stopped'
        : p.opening
        ? 'opening'
        : !f.hasFrame
        ? 'noFrame'
        : !f.isSeekable
        ? 'nativeUnseekable'
        : p.durationMs <= 0
        ? 'durationUnknown'
        : 'none';
    final status = p.failed
        ? 'playback failed'
        : p.missedResume > 0
        ? 'resume missed'
        : !p.canSeek
        ? 'seeking unavailable'
        : p._seeking != null
        ? 'seek pending'
        : 'seek enabled';
    return [
      'Luma $version | playback report v1',
      'Status: $status | blocked=$blocked',
      'phase=${f.phase.name} failure=${f.failure?.name ?? "none"} sourceError=${p.problem?.name ?? "none"}',
      if (_native.isNotEmpty) _native else 'native=no snapshot',
      'source=$category format=$ext access=$_resolved bytes=${v.bytes} metadata=${v.width}x${v.height} durationMs=${v.durationMs}',
      'headers=$headers',
      'mode=$route attempts=${f.attempts} softwareAllowed=${p.preferences.allowSoftwareVideo} preparation=${feed.preparation.value?.stage.name ?? "none"}',
      'canSeek=${p.canSeek} canMark=${p.canMark} nativeSeekable=${f.isSeekable} frame=${f.hasFrame}',
      'clockMs=${f.position.inMilliseconds} uiMs=${p.positionMs} pendingMs=${p._seeking ?? "-"} '
          'durationMs=${f.duration.inMilliseconds} displayDurationMs=${p.durationMs} bufferMs=${f.buffered.inMilliseconds}',
      'savedAtOpenMs=${_saved?.positionMs ?? "-"} savedDurationMs=${_saved?.durationMs ?? "-"} '
          'completed=${_saved?.completed ?? false} restart=$_restart requestedMs=$_requested '
          'firstFrameMs=${_firstPosition ?? "-"} missedMs=${p.missedResume}',
      'history=$_write bookmarkMs=${p.watch?.positionMs ?? "-"} repeat=${p.repeat.name} '
          'mark=${p.pendingMark?.point.name ?? "-"} loop=${p.section?.startMs ?? "-"}..${p.section?.endMs ?? "-"}',
      'picture=${f.width}x${f.height} rotation=${f.rotation} frames=${f.renderedFrames} drops=${f.droppedFrames} '
          'firstFrameDelayMs=${f.firstFrame?.inMilliseconds ?? "-"} speed=${feed.speed} play=${p.intended}',
      if (_seekFrames != null)
        'no new frame yet for target=$_seekMs baseline=$_seekFrames',
      if (_samples.isNotEmpty)
        'elapsedMs/clockMs/frames: ${_samples.join(" ")}',
      ..._events,
    ].join('\n');
  }
}

enum PlaybackAction { timeline, swipe, doubleTap, markA, markB, jump }
