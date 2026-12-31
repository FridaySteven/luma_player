import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_native_video_player/flutter_native_video_player.dart';

import '../../library/domain/local_video.dart';
import '../data/recording_headers.dart';
import '../domain/playback_rules.dart';

part 'playback_diagnostics.dart';

/// One route owns one native pool. Selection and timer callbacks must still
/// belong to the active queue entry before they can change what the user sees.
final class PlayerSession extends ChangeNotifier with WidgetsBindingObserver {
  PlayerSession({
    required this.queue,
    required this.library,
    required this.history,
    required this.preferences,
    required this.feed,
    this.restart = false,
  }) : index = queue.initialIndex,
       _preferredRepeat = preferences.repeat,
       _muted = preferences.muted,
       _points = Map.of(queue.history) {
    // Apply mute before the first native activation, even on a cold launch.
    if (feed.muted != _muted) feed.toggleMute();
    feed.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    final source = library;
    if (source is IncomingVideoSource) {
      // Android may resume the app before the new provider returns a
      // title. Release the old player before it can resume that decoder.
      _incoming = source.viewRequests.listen((_) {
        if (active && !stopped) stop();
      });
    }
  }

  StreamSubscription<void>? _incoming;
  final VideoQueue queue;
  final VideoLibrary library;
  final ViewingHistory history;
  final PlaybackPreferences preferences;
  final FeedPlayerController feed;
  final bool restart;
  final Map<String, WatchPoint> _points;
  final _paths = <int, String>{};
  final _clock = Stopwatch()..start();
  int index;
  int _serial = 0;
  int _pauseRevision = 0;
  int _lastCheckpoint = 0;
  int? _seeking;
  int _seekAt = 0;
  int _resume = 0;
  int _missedResume = 0;
  PlaybackDiagnostics? _diagnostics;
  PlaybackDiagnostics? get diagnostics => _diagnostics;
  WatchPoint? _checkpoint;
  int _lastPosition = 0;
  bool _seen = false;
  bool _prefetching = false;
  bool _ended = false;
  bool _closed = false;
  bool _leaving = false;
  bool _foreground = true;
  bool _playWhenOpened = true;
  bool _pauseAfterHold = false;
  bool _holding = false;
  bool _speedLocked = false;
  bool _changing = false;
  bool _failedWrite = false;
  bool _sleepExpired = false;
  bool opening = true;
  bool stopped = false;
  MediaProblem? problem;
  bool _muted;
  bool _preferenceFailed = false;
  QueueRepeat _preferredRepeat;
  QueueRepeat get repeat =>
      section == null ? _preferredRepeat : QueueRepeat.off;
  RepeatSection? section;
  SectionMark? _pendingMark;
  int _markRevision = 0;
  SectionMark? get pendingMark => _pendingMark;
  bool get canMark => ready && canSeek && durationMs >= RepeatSection.minimumMs;
  Timer? _boundary;
  Timer? _sleep;
  Timer? _sleepTicks;
  DateTime? _deadline;

  int get generation => _serial;

  /// A modal may restore playback only if there was no later pause request.
  int get pauseRevision => _pauseRevision;
  LocalVideo get video => queue.items[index];
  int get count => queue.items.length;
  FeedPlayback get frame =>
      feed.value.id == video.id ? feed.value : const FeedPlayback();
  bool get failed => problem != null || frame.phase == FeedPhase.failed;
  bool get ended => !stopped && frame.phase == FeedPhase.ended;
  bool get intended =>
      !stopped && !failed && (opening ? _playWhenOpened : feed.playWhenReady);
  bool get canSeek =>
      !stopped &&
      !opening &&
      frame.hasFrame &&
      frame.isSeekable &&
      durationMs > 0;
  bool get loading =>
      opening ||
      frame.phase == FeedPhase.buffering ||
      frame.phase == FeedPhase.preparing ||
      frame.phase == FeedPhase.selecting;
  bool get ready => !opening && !stopped && !failed && frame.hasFrame;
  int? get previous => neighborIndex(index, -1, count, repeat);
  int? get next => neighborIndex(index, 1, count, repeat);
  int get durationMs => frame.duration.inMilliseconds > 0
      ? frame.duration.inMilliseconds
      : (_points[video.id]?.durationMs ?? 0) > 0
      ? _points[video.id]!.durationMs
      : video.durationMs;
  int get positionMs => stopped ? 0 : _seeking ?? _lastPosition;
  int get resumedAt => _resume;
  int get missedResume => _missedResume;
  bool get holding => _holding && feed.isFastForwarding;
  bool get speedLocked => _speedLocked && feed.isFastForwarding;
  WatchPoint? get watch => _points[video.id];
  DateTime? get deadline => _deadline;
  int get secondsLeft =>
      ((_deadline?.difference(DateTime.now()).inMilliseconds ?? 0) / 1000)
          .ceil()
          .clamp(0, 86400);
  bool get active => !_closed && !_leaving;
  bool get foreground => _foreground;
  bool takeSleepNotice() {
    final value = _sleepExpired;
    _sleepExpired = false;
    return value;
  }

  bool takeWriteNotice() {
    final value = _failedWrite;
    _failedWrite = false;
    return value;
  }

  Future<void> start() => open(index, fromStart: restart);
  bool _valid(int token) => active && token == _serial;

  Future<void> open(
    int target, {
    bool fromStart = false,
    bool download = false,
  }) async {
    if (!active || target < 0 || target >= count) return;
    final last = video;
    save();
    final token = ++_serial;
    _boundary?.cancel();
    _changing = true;
    // A provider can take seconds to resolve the new item. Cancel pending
    // preparation now so the old source cannot allocate a decoder meanwhile.
    // An already displayed frame may stay paused until the normal handoff.
    if (feed.isStreamingMovie ||
        feed.preparation.value != null ||
        (feed.value.id != null && !feed.value.hasFrame)) {
      feed.stop();
    } else if (feed.playWhenReady) {
      feed.pause();
    }
    _resetHold();
    feed.endFastForward();
    _pendingMark = null;
    if (target != index || fromStart) section = null;
    index = target;
    _resume = fromStart
        ? 0
        : _points[video.id]?.resumeMs(video.durationMs) ?? 0;
    _missedResume = 0;
    _diagnostics = feed.collectDiagnostics
        ? PlaybackDiagnostics._(this, watch, _resume, fromStart)
        : null;
    _lastPosition = _resume;
    _checkpoint = null;
    _seeking = null;
    _seen = _ended = _prefetching = false;
    _lastCheckpoint = 0;
    problem = null;
    opening = true;
    stopped = false;
    _playWhenOpened = true;
    _changing = false;
    notifyListeners();
    try {
      // A new route has no outstanding source request. Start resolving
      // immediately, but still cancel pending work on every switch or retry.
      if (token > 1) await library.cancel();
      if (!_valid(token)) return;
      var path = _paths[index];
      if (path == null || last.id == video.id || download) {
        path = await library.resolve(video, download: download);
      }
      if (!_valid(token)) {
        if (path != null && !_paths.containsValue(path)) _release(path);
        return;
      }
      if (path == null || path.isEmpty) throw MediaProblem.unavailable;
      _diagnostics?._resolved = path.contains('/luma-session/')
          ? 'sessionCopy'
          : 'direct';
      final replaced = _paths[index];
      _paths[index] = path;
      final obsolete = <String>[
        if (replaced != null && replaced != path) replaced,
        for (final entry in _paths.entries)
          if ((entry.key - index).abs() > 1) entry.value,
      ];
      _paths.removeWhere((key, _) => (key - index).abs() > 1);
      _changing = true;
      if (feed.value.id == video.id) feed.stop();
      _publishWindow();
      feed.setLooping(repeat == QueueRepeat.single && section == null);
      final activeIndex = feed.videos.indexWhere((item) => item.id == video.id);
      // Open at the saved scene. Do not briefly promote a neighbor's frame
      // at zero or issue a separate seek and play while it is preparing.
      feed.select(
        activeIndex,
        autoplay: _playWhenOpened,
        initialPosition: _resume > 0 ? Duration(milliseconds: _resume) : null,
      );
      feed.settle(activeIndex);
      opening = false;
      _changing = false;
      for (final path in obsolete) {
        if (!_paths.containsValue(path)) _release(path);
      }
      _changed();
    } on Object catch (error) {
      if (!_valid(token)) return;
      _changing = true;
      feed.stop();
      _changing = false;
      opening = false;
      problem = error is MediaProblem ? error : MediaProblem.unavailable;
      notifyListeners();
    }
  }

  void _publishWindow() {
    final indices = _paths.keys.toList()..sort();
    feed.replaceVideos([
      for (final i in indices)
        FeedVideo(id: queue.items[i].id, uri: Uri.file(_paths[i]!)),
    ]);
  }

  Future<void> _warm(int token) async {
    for (final target in [index + 1, index - 1]) {
      if (!_valid(token) || !_foreground || stopped || failed) return;
      if (target < 0 || target >= count || _paths.containsKey(target)) continue;
      try {
        final path = await library.resolve(queue.items[target], probe: true);
        if (!_valid(token) || !_foreground || stopped || failed) return;
        if (path != null && path.isNotEmpty) {
          _paths[target] = path;
          _publishWindow();
        }
      } on Object {
        // Preloading is optional. A bad neighbor never interrupts playback.
      }
    }
  }

  void _release(String path) {
    unawaited(library.release(path).catchError((Object _) {}));
  }

  void _changed() {
    if (!active) return;
    // Both speaker buttons and the volume slider share this controller.
    // Only crossing zero changes the saved mute preference.
    final muteChanged = _muted != feed.muted;
    if (muteChanged) {
      _muted = feed.muted;
      _persist(preferences.setMuted(_muted));
    }
    if (_changing) return;
    if (opening || stopped || feed.value.id != video.id) {
      if (muteChanged) notifyListeners();
      return;
    }
    final state = frame;
    _diagnostics?._sample(state);
    if (_holding || _speedLocked) {
      // The controller also ends temporary speed on an interruption, a
      // preset change or loss of focus. A lock belongs to this video only.
      if (failed ||
          ended ||
          feed.isInPictureInPicture ||
          !feed.isFastForwarding) {
        final pauseAgain =
            _pauseAfterHold && feed.playWhenReady && !failed && !ended;
        _resetHold();
        if (pauseAgain) {
          pause();
          return;
        }
        if (feed.isFastForwarding) {
          feed.endFastForward();
          return;
        }
      }
    }
    if (state.phase == FeedPhase.failed) {
      _pendingMark = null;
      cancelMarkRead();
    }
    final time = _clock.elapsedMilliseconds;
    final live = state.hasFrame || (feed.backgroundAudioEnabled && _seen);
    if (live) {
      final actual = state.position.inMilliseconds;
      if (_seeking case final target?) {
        if ((actual - target).abs() <= 400 || time - _seekAt >= 2500) {
          _diagnostics?._event(
            'seek clock target=$target actual=$actual elapsed=${time - _seekAt}ms '
            'frames=${state.renderedFrames} matched=${(actual - target).abs() <= 400}',
          );
          _seeking = null;
        }
      }
      if (_seeking == null) _lastPosition = actual;
      if (!_seen) {
        _seen = true;
        // A readable duration is not proof of random access. Check the first
        // native picture before announcing a resume or replacing its bookmark.
        if (_resume > 0 &&
            (!state.isSeekable ||
                actual == 0 ||
                actual < _resume - 500 ||
                actual > _resume + 1500)) {
          _missedResume = _resume;
          _resume = 0;
        }
        _lastCheckpoint = time;
        save();
      }
      if (!_prefetching && _foreground && state.hasFrame) {
        _prefetching = true;
        unawaited(_warm(_serial));
      }
    }
    if (state.phase == FeedPhase.ended && !_ended && _seeking == null) {
      _ended = true;
      _boundary?.cancel();
      final token = _serial;
      final pauseAtEnd = _pauseRevision;
      if (section == null) {
        if (durationMs > 0) _lastPosition = durationMs;
        save(completed: true);
      }
      scheduleMicrotask(() {
        if (!_valid(token) ||
            pauseAtEnd != _pauseRevision ||
            _seeking != null ||
            !_ended ||
            !ended ||
            !_foreground ||
            feed.isInPictureInPicture) {
          return;
        }
        if (section != null) {
          _restartSection();
          return;
        }
        final target = nextAtEnd(index, count, repeat);
        if (target == index) {
          replay();
        } else if (target != null) {
          unawaited(open(target, fromStart: true));
        }
      });
    } else if (state.phase != FeedPhase.ended) {
      _ended = false;
      if (live && time - _lastCheckpoint >= 3000) {
        _lastCheckpoint = time;
        save();
      }
      _scheduleBoundary();
    }
    notifyListeners();
  }

  void save({bool completed = false}) {
    if (!_seen || stopped || opening || !active) return;
    final finished = completed || (_ended && section == null);
    if (!finished && positionMs < _missedResume) return;
    _missedResume = 0;
    // Pause, app visibility, route exit and disposal can all checkpoint the
    // same frame. Coalesce only within this opening, and retry failed writes.
    final previous = _checkpoint;
    if (previous != null &&
        previous.positionMs == positionMs &&
        previous.durationMs == durationMs &&
        previous.completed == finished) {
      return;
    }
    final point = WatchPoint(
      positionMs: positionMs,
      durationMs: durationMs,
      watchedMs: DateTime.now().millisecondsSinceEpoch,
      completed: finished,
    );
    _checkpoint = point;
    _points[video.id] = point;
    final report = _diagnostics;
    if (report != null) report._write = 'pending';
    unawaited(
      history
          .save(video.id, point)
          .then<void>((_) {
            if (report != null && identical(_checkpoint, point)) {
              report._write = 'saved';
            }
          })
          .catchError((Object _) {
            if (report != null && identical(_checkpoint, point)) {
              report._write = 'failed';
            }
            if (identical(_checkpoint, point)) _checkpoint = null;
            if (active && !_failedWrite) {
              _failedWrite = true;
              notifyListeners();
            }
          }),
    );
  }

  /// The library reloads as soon as the route pops, before disposal.
  /// Commit once and ignore late frames during the closing transition.
  void leave() {
    if (!active) return;
    cancelMarkRead();
    if (feed.preparation.value != null || feed.isStreamingMovie) {
      stop();
    } else {
      pause();
    }
    _leaving = true;
    _sleep?.cancel();
    _sleepTicks?.cancel();
  }

  void stop() {
    if (_closed) return;
    save();
    _serial++;
    _boundary?.cancel();
    section = null;
    _pendingMark = null;
    _seeking = null;
    _resetHold();
    _seen = false;
    opening = false;
    stopped = true;
    problem = null;
    _changing = true;
    feed.stop();
    _changing = false;
    unawaited(library.cancel());
    setSleep(null);
  }

  void playPause() {
    if (stopped) {
      unawaited(open(index, fromStart: true));
      return;
    }
    if (failed) {
      unawaited(open(index, download: problem == MediaProblem.cloud));
      return;
    }
    if (opening) {
      _playWhenOpened = !_playWhenOpened;
      notifyListeners();
      return;
    }
    if (ended) {
      replay();
      return;
    }
    if (intended) {
      pause();
    } else {
      feed.play();
    }
  }

  void pause() {
    _pauseRevision++;
    _playWhenOpened = false;
    _resetHold();
    _boundary?.cancel();
    if (!opening && !stopped) feed.pause();
    save();
    notifyListeners();
  }

  void replay() {
    if (!canSeek) {
      unawaited(open(index, fromStart: true));
      return;
    }
    _seek(section?.startMs ?? 0);
    feed.play();
    notifyListeners();
  }

  void skip(int direction) {
    final target = direction > 0 ? next : previous;
    if (target == null) return;
    if (target == index) {
      replay();
      return;
    }
    unawaited(open(target));
  }

  void seek(int target) {
    if (!canSeek) return;
    _seek(section?.clamp(target) ?? target.clamp(0, durationMs));
    save();
    notifyListeners();
  }

  void _seek(int position) {
    _diagnostics?._seek(position);
    cancelMarkRead();
    _missedResume = 0;
    _boundary?.cancel();
    _seeking = position;
    _lastPosition = position;
    _seekAt = _clock.elapsedMilliseconds;
    _ended = false;
    feed.seekTo(Duration(milliseconds: position));
  }

  void beginHold() {
    if (!ready ||
        holding ||
        ended ||
        !_foreground ||
        feed.isInPictureInPicture) {
      return;
    }
    _holding = true;
    if (speedLocked) {
      notifyListeners();
      return;
    }
    _pauseAfterHold = !intended;
    feed.fastForward();
    if (!feed.isFastForwarding) _resetHold();
  }

  void changeHoldSpeed(double rate) {
    if (holding && holdSpeeds.contains(rate) && rate != feed.speed) {
      feed.fastForward(rate);
    }
  }

  void toggleSpeedLock() {
    if (!holding) return;
    _speedLocked = !_speedLocked;
    notifyListeners();
  }

  void _resetHold() {
    _holding = _speedLocked = _pauseAfterHold = false;
  }

  void endHold({bool cancel = false}) {
    if (!_holding && !cancel) return;
    if (speedLocked && !cancel) {
      _holding = false;
      notifyListeners();
      return;
    }
    final restorePause = _pauseAfterHold && feed.playWhenReady;
    _resetHold();
    feed.endFastForward();
    if (restorePause) pause();
  }

  void _persist(Future<void> write) {
    unawaited(
      write.catchError((Object _) {
        if (_closed) return;
        _preferenceFailed = true;
        notifyListeners();
      }),
    );
  }

  bool takePreferenceNotice() {
    final failed = _preferenceFailed;
    _preferenceFailed = false;
    return failed;
  }

  void setRepeat(QueueRepeat value) {
    if (_closed) return;
    cancelMarkRead();
    _pendingMark = null;
    section = null;
    _boundary?.cancel();
    _preferredRepeat = value;
    _persist(preferences.setRepeat(value));
    feed.setLooping(value == QueueRepeat.single);
    notifyListeners();
  }

  // Cancel a sample in flight without discarding a point already placed.
  void cancelMarkRead() => _markRevision++;

  /// Place a cue without opening a modal or changing playback intent.
  /// A repeated tap on the same letter moves just that marker.
  Future<MarkOutcome> markPoint(SectionPoint point) async {
    _diagnostics?._event('mark ${point.name} at=$positionMs allowed=$canMark');
    if (_closed ||
        !canMark ||
        section != null ||
        !_foreground ||
        feed.isInPictureInPicture) {
      return MarkOutcome.cancelled;
    }
    final token = _serial;
    final revision = ++_markRevision;
    final fallback = positionMs;
    final sample = _seeking == null && intended && frame.isPlaying
        ? await feed.readPosition().timeout(
            const Duration(milliseconds: 180),
            onTimeout: () => null,
          )
        : null;
    if (!_valid(token) ||
        revision != _markRevision ||
        !canMark ||
        !_foreground ||
        feed.isInPictureInPicture) {
      return MarkOutcome.cancelled;
    }

    final ms = (sample?.inMilliseconds ?? fallback).clamp(0, durationMs);
    final other = _pendingMark;
    if (other == null || point == other.point) {
      final room = point == SectionPoint.a ? durationMs - ms : ms;
      if (room < RepeatSection.minimumMs) return MarkOutcome.invalid;
      _pendingMark = (point: point, ms: ms);
      notifyListeners();
      return MarkOutcome.pending;
    }
    final range = point == SectionPoint.a
        ? RepeatSection(ms, other.ms)
        : RepeatSection(other.ms, ms);
    if (!range.validFor(durationMs)) return MarkOutcome.invalid;
    setSection(range, autoplay: intended);
    return MarkOutcome.looping;
  }

  void setSection(RepeatSection? next, {bool autoplay = true}) {
    if (next != null && (!canSeek || !next.validFor(durationMs))) return;
    cancelMarkRead();
    _pendingMark = null;
    _boundary?.cancel();
    section = next;
    // A section temporarily takes priority over the user's queue mode.
    feed.setLooping(repeat == QueueRepeat.single);
    if (next != null) {
      _seek(next.startMs);
      if (autoplay && !feed.playWhenReady) feed.play();
    }
    notifyListeners();
  }

  void _scheduleBoundary() {
    _boundary?.cancel();
    final range = section;
    if (range == null || _seeking != null || !frame.isPlaying || !intended) {
      return;
    }
    final remaining = range.endMs - positionMs;
    if (remaining > 1000 * feed.speed && positionMs >= range.startMs) return;
    final token = _serial;
    _boundary = Timer(
      Duration(
        milliseconds: positionMs < range.startMs
            ? 0
            : (remaining / feed.speed).round().clamp(0, 1000),
      ),
      () {
        if (_valid(token) &&
            section == range &&
            frame.isPlaying &&
            intended &&
            _seeking == null) {
          _restartSection();
        }
      },
    );
  }

  void _restartSection() {
    final start = section?.startMs;
    if (start == null || !canSeek) return;
    _seek(start);
    if (!feed.playWhenReady) feed.play();
    notifyListeners();
  }

  void setSleep(Duration? duration) {
    _sleep?.cancel();
    _sleepTicks?.cancel();
    _deadline = null;
    if (duration != null && duration > Duration.zero) {
      _deadline = DateTime.now().add(duration);
      _sleep = Timer(duration, _expireSleep);
      _sleepTicks = Timer.periodic(const Duration(seconds: 1), (_) {
        if (secondsLeft == 0) {
          _expireSleep();
        } else {
          notifyListeners();
        }
      });
    }
    notifyListeners();
  }

  void _expireSleep() {
    if (_closed || _deadline == null) return;
    _sleepExpired = true;
    _sleep?.cancel();
    _sleepTicks?.cancel();
    _deadline = null;
    pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!active) return;
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      cancelMarkRead();
      endHold(cancel: true);
      save();
      if (!feed.backgroundAudioEnabled && !feed.isInPictureInPicture) {
        _boundary?.cancel();
      }
    } else {
      if (_deadline != null && secondsLeft == 0) _expireSleep();
      if (section != null) _scheduleBoundary();
    }
    notifyListeners();
  }

  @override
  void didHaveMemoryPressure() {
    _prefetching = true;
    library.clearThumbnails();
  }

  @override
  void dispose() {
    if (_closed) return;
    save();
    _closed = true;
    _serial++;
    _sleep?.cancel();
    _sleepTicks?.cancel();
    _boundary?.cancel();
    unawaited(_incoming?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    feed.removeListener(_changed);
    feed.dispose();
    unawaited(library.cancel());
    for (final path in _paths.values) {
      _release(path);
    }
    super.dispose();
  }
}
