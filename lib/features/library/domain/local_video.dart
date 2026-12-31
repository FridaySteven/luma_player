import 'dart:typed_data';

enum LibraryAccess {
  initial,
  full,
  limited,
  denied,
  blocked;

  bool get readable => this == full || this == limited;
}

enum LibraryView { list, grid }

enum LibraryOrder { recent, title, duration, lastPlayed }

enum MediaProblem { unavailable, permission, cloud, storage }

/// A private app import has a file path. Photos / MediaStore items have a
/// stable platform identifier and are opened lazily when selected.
final class LocalVideo {
  const LocalVideo({
    required this.id,
    required this.name,
    required this.addedMs,
    required this.durationMs,
    this.modifiedMs = 0,
    this.width = 0,
    this.height = 0,
    this.bytes = 0,
    this.path,
  });

  final String id;
  final String name;
  final int addedMs;
  final int durationMs;
  final int modifiedMs;
  final int width;
  final int height;
  final int bytes;
  final String? path;

  String get cacheKey => '$id:$modifiedMs';
  bool get imported => path != null;
  bool sameFile(LocalVideo other) =>
      id == other.id &&
      path == other.path &&
      name == other.name &&
      modifiedMs == other.modifiedMs &&
      bytes == other.bytes;
  int get _dot => name.lastIndexOf('.');
  String get title =>
      _dot > 0 && _dot < name.length - 1 ? name.substring(0, _dot) : name;
  String get extension =>
      title == name ? '' : name.substring(_dot + 1).toUpperCase();
  int get shortEdge => width < height ? width : height;
  String get resolution => switch (shortEdge) {
    >= 4320 => '8K',
    >= 2160 => '4K',
    > 0 => '${shortEdge}p',
    _ => '',
  };

  bool recentlyAdded(DateTime now) {
    final age = now.millisecondsSinceEpoch - addedMs;
    return addedMs > 0 &&
        age >= 0 &&
        age < const Duration(days: 7).inMilliseconds;
  }
}

final class WatchPoint {
  const WatchPoint({
    required this.positionMs,
    required this.durationMs,
    required this.watchedMs,
    this.completed = false,
  });
  final int positionMs;
  final int durationMs;
  final int watchedMs;
  final bool completed;

  double get fraction => completed
      ? 1
      : durationMs <= 0
      ? 0
      : (positionMs / durationMs).clamp(0, 1);
  bool get inProgress =>
      !completed &&
      positionMs > 0 &&
      (durationMs <= 0 || positionMs < durationMs);

  int resumeMs(int actualDurationMs) {
    if (!inProgress) return 0;
    if (actualDurationMs > 0 && positionMs >= actualDurationMs) return 0;
    return positionMs;
  }
}

final class LibraryBatch {
  const LibraryBatch(this.items, this.total);
  final List<LocalVideo> items;
  final int total;
}

/// Optional source of one-shot Open with requests. Reading a request never
/// changes gallery permissions or adds the file to the imported library.
abstract interface class IncomingVideoSource implements VideoLibrary {
  /// Both the library and any active player observe this broadcast. Only
  /// the library consumes the grant via [takeViewRequest].
  Stream<void> get viewRequests;
  Future<LocalVideo?> takeViewRequest();
}

/// A system prompt can be declined after an older OS removed some items.
/// Only identifiers confirmed removed may lose their watch history.
typedef DeletionResult = ({Set<String> removed, bool cancelled});

abstract interface class VideoLibrary {
  Stream<void> get changes;
  Future<LibraryAccess> access({bool request = false});
  Future<bool> settings();
  Stream<LibraryBatch> scan(LibraryAccess access);
  Future<int> importVideos();
  Future<void> removeImport(LocalVideo video);
  Future<DeletionResult> deleteVideos(List<LocalVideo> videos);
  Future<Uint8List?> thumbnail(LocalVideo video, {bool large = false});

  /// Returns an existing cover without scheduling a second media decoder.
  Uint8List? cachedThumbnail(LocalVideo video);
  void clearThumbnails();
  Future<String?> resolve(
    LocalVideo video, {
    bool probe = false,
    bool download = false,
  });
  Future<void> cancel();
  Future<void> release(String path);
}

abstract interface class ViewingHistory {
  Future<Map<String, WatchPoint>> read();
  Future<void> save(String id, WatchPoint point);
  Future<void> forget(String id);
  Future<void> forgetAll(Set<String> ids);
  LibraryView get view;
  LibraryOrder get order;
  Future<void> setView(LibraryView view);
  Future<void> setOrder(LibraryOrder order);
}

/// The player owns a frozen ordering. A rescan or sort in the library never
/// reassigns the meaning of Previous and Next during playback.
final class VideoQueue {
  VideoQueue(
    List<LocalVideo> videos,
    this.initialIndex,
    Map<String, WatchPoint> points,
  ) : items = List.unmodifiable(videos),
      history = Map.unmodifiable(points) {
    RangeError.checkValidIndex(initialIndex, items);
  }
  final List<LocalVideo> items;
  final int initialIndex;
  final Map<String, WatchPoint> history;
}

List<LocalVideo> arrangeVideos(
  Iterable<LocalVideo> source,
  String search,
  LibraryOrder order,
  Map<String, WatchPoint> progress,
) {
  final needle = search.trim().toLowerCase();
  final selected = source
      .where((v) => needle.isEmpty || v.name.toLowerCase().contains(needle))
      .toList();
  selected.sort((a, b) {
    final c = switch (order) {
      LibraryOrder.recent => b.addedMs.compareTo(a.addedMs),
      LibraryOrder.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
      LibraryOrder.duration => b.durationMs.compareTo(a.durationMs),
      LibraryOrder.lastPlayed => (progress[b.id]?.watchedMs ?? 0).compareTo(
        progress[a.id]?.watchedMs ?? 0,
      ),
    };
    if (c != 0) return c;
    final timeOrder = b.addedMs.compareTo(a.addedMs);
    if (timeOrder != 0) return timeOrder;
    return a.id.compareTo(b.id);
  });
  return List.unmodifiable(selected);
}
