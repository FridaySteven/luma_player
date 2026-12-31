part of 'library_bloc.dart';

enum LibraryNotice {
  importFailed,
  historyFailed,
  settingsFailed,
  removeFailed,
  removePartial,
}

final class LibraryState {
  LibraryState({
    required this.view,
    required this.order,
    this.access = LibraryAccess.initial,
    this.items = const [],
    this.history = const {},
    this.query = '',
    this.busy = true,
    this.importing = false,
    this.deleting = false,
    this.failed = false,
    this.total = 0,
    this.notice,
    this.noticeId = 0,
    List<LocalVideo>? visible,
  }) : visible = visible ?? arrangeVideos(items, query, order, history);

  final LibraryView view;
  final LibraryOrder order;
  final LibraryAccess access;
  final List<LocalVideo> items;
  final List<LocalVideo> visible;
  final Map<String, WatchPoint> history;
  final String query;
  final bool busy;
  final bool importing;
  final bool deleting;
  final bool failed;
  final int total;
  final LibraryNotice? notice;
  final int noticeId;

  late final LocalVideo? resume = _lastPlayed();
  LocalVideo? _lastPlayed() {
    if (query.isNotEmpty) return null;
    LocalVideo? latest;
    var time = 0;
    for (final item in items) {
      final point = history[item.id];
      if (point == null || !point.inProgress || point.watchedMs <= time) {
        continue;
      }
      latest = item;
      time = point.watchedMs;
    }
    return latest;
  }

  LibraryState copy({
    LibraryView? view,
    LibraryOrder? order,
    LibraryAccess? access,
    List<LocalVideo>? items,
    Map<String, WatchPoint>? history,
    String? query,
    bool? busy,
    bool? importing,
    bool? deleting,
    bool? failed,
    int? total,
    LibraryNotice? notice,
  }) => LibraryState(
    view: view ?? this.view,
    order: order ?? this.order,
    access: access ?? this.access,
    items: items ?? this.items,
    history: history ?? this.history,
    visible: items == null && history == null && query == null && order == null
        ? visible
        : null,
    query: query ?? this.query,
    busy: busy ?? this.busy,
    importing: importing ?? this.importing,
    deleting: deleting ?? this.deleting,
    failed: failed ?? this.failed,
    total: total ?? this.total,
    notice: notice,
    noticeId: notice == null ? noticeId : noticeId + 1,
  );
}
