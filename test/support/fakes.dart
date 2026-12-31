import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_native_video_player/flutter_native_video_player.dart';
import 'package:luma_player/features/library/domain/local_video.dart';
import 'package:luma_player/features/player/domain/playback_rules.dart';
import 'package:luma_player/features/player/presentation/player_session.dart';

const movie = LocalVideo(
  id: 'id:a',
  name: 'Another.sunset.mp4',
  addedMs: 100,
  durationMs: 45000,
  width: 1920,
  height: 1080,
);
const other = LocalVideo(
  id: 'id:b',
  name: 'Beach.mov',
  addedMs: 300,
  durationMs: 32000,
  width: 1080,
  height: 1920,
);
const silent = LocalVideo(
  id: 'id:c',
  name: 'Film.mkv',
  addedMs: 200,
  durationMs: 19000,
  width: 3840,
  height: 2160,
);
const point = WatchPoint(positionMs: 5600, durationMs: 45000, watchedMs: 100);

final class MemoryPlaybackPreferences implements PlaybackPreferences {
  @override
  bool allowSoftwareVideo = true;
  @override
  Future<void> setSoftwareVideo(bool value) async {
    allowSoftwareVideo = value;
  }

  @override
  bool muted = false;
  @override
  QueueRepeat repeat = QueueRepeat.off;
  int muteWrites = 0;
  bool fail = false;

  @override
  Future<void> setMuted(bool value) async {
    muteWrites++;
    if (fail) throw StateError('mute failed');
    muted = value;
  }

  @override
  Future<void> setRepeat(QueueRepeat value) async {
    if (fail) throw StateError('repeat failed');
    repeat = value;
  }
}

final class MemoryHistory implements ViewingHistory {
  final records = <String, WatchPoint>{};
  int saves = 0;
  bool fail = false;
  @override
  LibraryView view = LibraryView.list;
  @override
  LibraryOrder order = LibraryOrder.recent;
  @override
  Future<void> setView(LibraryView value) async => view = value;
  @override
  Future<void> setOrder(LibraryOrder value) async => order = value;
  @override
  Future<Map<String, WatchPoint>> read() async => Map.of(records);
  @override
  Future<void> save(String id, WatchPoint point) async {
    if (fail) throw StateError('write failed');
    saves++;
    records[id] = point;
  }

  @override
  Future<void> forget(String id) async {
    records.remove(id);
  }

  @override
  Future<void> forgetAll(Set<String> ids) async {
    for (final id in ids) {
      records.remove(id);
    }
  }
}

final class ViewLibrary extends MemoryLibrary implements IncomingVideoSource {
  final pending = StreamController<void>.broadcast();
  LocalVideo? selected;

  @override
  Stream<void> get viewRequests => pending.stream;

  @override
  Future<LocalVideo?> takeViewRequest() async {
    final item = selected;
    selected = null;
    return item;
  }
}

base class MemoryLibrary implements VideoLibrary {
  List<LocalVideo> videos = [movie, other, silent];
  LibraryAccess permission = LibraryAccess.full;
  LibraryAccess onRequest = LibraryAccess.full;
  int requests = 0, scans = 0, settingsOpens = 0, clears = 0, cancellations = 0;
  bool fail = false;
  Completer<void>? gate;
  final changed = StreamController<void>.broadcast();
  final requestsInFlight = <String, Completer<String?>>{};
  final released = <String>[];
  final errors = <String, MediaProblem>{};
  final probed = <String>[];
  final downloads = <String>[];
  final deletions = <List<LocalVideo>>[];
  Future<DeletionResult> Function(List<LocalVideo>)? onDelete;
  @override
  Stream<void> get changes => changed.stream;
  @override
  Future<LibraryAccess> access({bool request = false}) async {
    if (request) {
      requests++;
      permission = onRequest;
    }
    return permission;
  }

  @override
  Future<bool> settings() async {
    settingsOpens++;
    return true;
  }

  @override
  Stream<LibraryBatch> scan(LibraryAccess access) async* {
    scans++;
    if (gate != null) await gate!.future;
    if (fail) throw MediaProblem.unavailable;
    final visible = videos.where((v) => access.readable || v.imported).toList();
    yield LibraryBatch(visible.take(1).toList(), visible.length);
    yield LibraryBatch(visible, visible.length);
  }

  @override
  Future<int> importVideos() async => throw MediaProblem.storage;
  @override
  Future<void> removeImport(LocalVideo video) async {
    if (!video.imported) throw MediaProblem.permission;
    videos.remove(video);
  }

  @override
  Future<DeletionResult> deleteVideos(List<LocalVideo> items) async {
    deletions.add(items);
    final result =
        await onDelete?.call(items) ??
        (removed: items.map((v) => v.id).toSet(), cancelled: false);
    videos.removeWhere((v) => result.removed.contains(v.id));
    return result;
  }

  @override
  Future<Uint8List?> thumbnail(LocalVideo video, {bool large = false}) async =>
      null;
  @override
  Uint8List? cachedThumbnail(LocalVideo video) => null;
  @override
  void clearThumbnails() => clears++;
  @override
  Future<String?> resolve(
    LocalVideo video, {
    bool probe = false,
    bool download = false,
  }) async {
    if (probe) probed.add(video.id);
    if (download) downloads.add(video.id);
    if (errors[video.id] case final error? when !download) throw error;
    if (requestsInFlight[video.id] case final task?) return task.future;
    return '/media/${video.name}';
  }

  @override
  Future<void> cancel() async => cancellations++;
  @override
  Future<void> release(String path) async => released.add(path);
}

/// Synthetic native frame events for deterministic selection and boundary races.
final class TestFeed extends FeedPlayerController {
  TestFeed({super.collectDiagnostics}) : super(videos: const [], loop: false);
  final requests = <String>[];
  final starts = <Duration?>[];
  final seeks = <int>[];
  int stops = 0;
  int maxWindow = 0;
  String? current;
  bool playing = false;
  double? _temporarySpeed;

  @override
  double get speed => _temporarySpeed ?? super.speed;
  @override
  bool get isFastForwarding => _temporarySpeed != null;
  @override
  void fastForward([double rate = 2]) {
    _temporarySpeed = rate;
    play();
  }

  @override
  void endFastForward() {
    if (_temporarySpeed == null) return;
    _temporarySpeed = null;
    notifyListeners();
  }

  @override
  void setSpeed(double speed) {
    _temporarySpeed = null;
    super.setSpeed(speed);
  }

  Future<Duration?> Function()? sample;

  @override
  Future<Duration?> readPosition() async => sample?.call();

  @override
  bool get playWhenReady => playing;
  @override
  void replaceVideos(List<FeedVideo> videos) {
    if (videos.length > maxWindow) maxWindow = videos.length;
    super.replaceVideos(videos);
  }

  @override
  void select(
    int index, {
    bool scrolling = false,
    bool autoplay = true,
    Duration? initialPosition,
  }) {
    starts.add(initialPosition);
    playing = autoplay;
    current = videos[index].id;
    requests.add(current!);
    value = FeedPlayback(id: current, index: index, phase: FeedPhase.selecting);
  }

  @override
  void settle(int index) {}
  @override
  void stop() {
    stops++;
    _temporarySpeed = null;
    playing = false;
    current = null;
    value = const FeedPlayback();
  }

  @override
  void play() {
    playing = true;
    notifyListeners();
  }

  @override
  void pause() {
    playing = false;
    _temporarySpeed = null;
    notifyListeners();
  }

  @override
  void seekTo(Duration position) => seeks.add(position.inMilliseconds);
  void report(
    int ms, {
    int length = 45000,
    FeedPhase? phase,
    String? id,
    bool withFrame = true,
    bool seekable = true,
  }) {
    if (phase == FeedPhase.ended || phase == FeedPhase.failed) playing = false;
    value = FeedPlayback(
      id: id ?? current,
      textureId: withFrame ? 5 : null,
      isSeekable: seekable,
      width: 1920,
      height: 1080,
      phase: phase ?? (playing ? FeedPhase.playing : FeedPhase.paused),
      position: Duration(milliseconds: ms),
      duration: Duration(milliseconds: length),
      audioSelected: true,
      renderedFrames: 5,
    );
  }
}

PlayerSession session({
  MemoryLibrary? library,
  MemoryHistory? history,
  PlaybackPreferences? preferences,
  TestFeed? feed,
  int index = 0,
  bool restart = false,
}) {
  final source = library ?? MemoryLibrary();
  final records = history ?? MemoryHistory();
  return PlayerSession(
    queue: VideoQueue(source.videos, index, records.records),
    library: source,
    history: records,
    preferences: preferences ?? MemoryPlaybackPreferences(),
    feed: feed ?? TestFeed(),
    restart: restart,
  );
}
