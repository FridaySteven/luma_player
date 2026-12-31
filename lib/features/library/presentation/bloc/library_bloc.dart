import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/local_video.dart';

part 'library_event.dart';
part 'library_state.dart';

final class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  LibraryBloc(this.library, this._history)
    : super(LibraryState(view: _history.view, order: _history.order)) {
    on<_Refresh>(_refresh);
    on<ChooseLayout>((event, emit) async {
      emit(state.copy(view: event.value));
      await _store(_history.setView(event.value), emit);
    });
    on<ChangeSort>((event, emit) async {
      emit(state.copy(order: event.order));
      await _store(_history.setOrder(event.order), emit);
    });
    on<SearchVideos>((event, emit) => emit(state.copy(query: event.text)));
    on<ReloadProgress>((event, emit) => _loadHistory(emit));
    on<ForgetPosition>((event, emit) async {
      await _store(_history.forget(event.video.id), emit);
      await _loadHistory(emit);
    });
    on<ImportVideos>((event, emit) async {
      if (state.importing || state.deleting) return;
      emit(state.copy(importing: true));
      try {
        if (await library.importVideos() > 0) _rescan();
      } on Object {
        emit(state.copy(notice: LibraryNotice.importFailed));
        _rescan();
      } finally {
        emit(state.copy(importing: false));
      }
    });
    on<DeleteVideos>(_delete);
    _changes = library.changes.listen((_) => _rescan());
    final source = library;
    if (source is IncomingVideoSource) {
      _requests = source.viewRequests.listen((_) => add(const _ViewRequest()));
      on<_ViewRequest>((event, emit) async => _takeRequest(emit));
    }
    unawaited(refresh(initial: true));
  }

  final VideoLibrary library;
  final ViewingHistory _history;
  late final StreamSubscription<void> _changes;
  Completer<void>? _pending;
  bool _again = false;
  bool _requestNext = false;
  int _historyRead = 0;
  int _openRevision = 0;
  StreamSubscription<void>? _requests;
  final _open = StreamController<VideoQueue>.broadcast();
  Stream<VideoQueue> get openRequests => _open.stream;

  Future<void> _delete(DeleteVideos event, Emitter<LibraryState> emit) async {
    if (event.videos.isEmpty || state.deleting || state.importing) return;
    final current = {for (final item in state.items) item.id: item};
    final selected = <String>{};
    for (final item in event.videos) {
      if (!selected.add(item.id) || current[item.id]?.sameFile(item) != true) {
        emit(state.copy(notice: LibraryNotice.removeFailed));
        return;
      }
    }
    emit(state.copy(deleting: true));
    try {
      final result = await library.deleteVideos(event.videos);
      final removed = result.removed.intersection(selected);
      if (removed.isNotEmpty) {
        await _store(_history.forgetAll(removed), emit);
      }
      if (emit.isDone || isClosed) return;
      if (result.cancelled && removed.isNotEmpty) {
        emit(state.copy(notice: LibraryNotice.removePartial));
      } else if (!result.cancelled && removed.length != selected.length) {
        emit(state.copy(notice: LibraryNotice.removeFailed));
      }
    } on Object {
      if (!emit.isDone) emit(state.copy(notice: LibraryNotice.removeFailed));
    } finally {
      if (!emit.isDone && !isClosed) {
        emit(state.copy(deleting: false));
        _rescan();
      }
    }
  }

  Future<bool> _takeRequest(Emitter<LibraryState> emit) async {
    final source = library;
    if (source is! IncomingVideoSource) return false;
    try {
      final video = await source.takeViewRequest();
      if (video == null || isClosed || emit.isDone) return false;
      final ticket = ++_openRevision;
      var history = state.history;
      try {
        history = await _history.read();
      } on Object {
        // The video remains playable if history is unavailable.
      }
      if (!isClosed && !emit.isDone && ticket == _openRevision) {
        _open.add(VideoQueue([video], 0, history));
      }
      return true;
    } on Object {
      if (!isClosed && !emit.isDone) {
        emit(state.copy(notice: LibraryNotice.importFailed));
      }
      return true;
    }
  }

  Future<void> refresh({bool request = false, bool initial = false}) {
    if (isClosed) return Future.value();
    final active = _pending;
    if (active != null) {
      if (request) _requestNext = true;
      return active.future;
    }
    final next = _pending = Completer<void>();
    add(_Refresh(request, initial));
    return next.future;
  }

  void _rescan() {
    if (_pending != null) {
      _again = true;
      return;
    }
    unawaited(refresh());
  }

  Future<void> _store(Future<void> task, Emitter<LibraryState> emit) async {
    try {
      await task;
    } on Object {
      if (!emit.isDone) emit(state.copy(notice: LibraryNotice.historyFailed));
    }
  }

  Future<void> _loadHistory(Emitter<LibraryState> emit) async {
    final ticket = ++_historyRead;
    try {
      final rows = await _history.read();
      if (!emit.isDone && _historyRead == ticket) {
        emit(state.copy(history: Map.unmodifiable(rows)));
      }
    } on Object {
      if (!emit.isDone) emit(state.copy(notice: LibraryNotice.historyFailed));
    }
  }

  Future<void> _refresh(_Refresh event, Emitter<LibraryState> emit) async {
    var ask = event.request;
    var initial = event.initial;
    try {
      do {
        _again = false;
        emit(state.copy(busy: true, failed: false));
        try {
          if (initial && await _takeRequest(emit)) initial = false;
          if (isClosed || emit.isDone) return;
          var access = await library.access();
          if (ask && access == LibraryAccess.blocked) {
            if (!await library.settings()) {
              emit(state.copy(notice: LibraryNotice.settingsFailed));
            }
          } else if (ask || initial && access == LibraryAccess.initial) {
            access = await library.access(request: true);
          }
          if (emit.isDone) return;
          if (state.access != access || access == LibraryAccess.limited) {
            library.clearThumbnails();
            final imports = state.items
                .where((v) => v.imported)
                .toList(growable: false);
            emit(
              state.copy(items: imports, access: access, total: imports.length),
            );
          }
          await _loadHistory(emit);
          final seen = <String, LocalVideo>{};
          var lastCount = 0;
          var first = true;
          await for (final batch in library.scan(access)) {
            if (emit.isDone || isClosed) return;
            for (final item in batch.items) {
              seen[item.id] = item;
            }
            // Yield a first page immediately. Grow the interval for large
            // libraries rather than re-sorting every page of a long scan.
            if (first ||
                seen.length >= lastCount * 2 ||
                seen.length >= batch.total) {
              emit(
                state.copy(
                  access: access,
                  items: List.unmodifiable(seen.values),
                  total: batch.total,
                ),
              );
              lastCount = seen.length;
              first = false;
            }
          }
          emit(
            state.copy(
              items: List.unmodifiable(seen.values),
              total: seen.length,
              access: access,
              busy: false,
            ),
          );
        } on Object {
          if (!emit.isDone) emit(state.copy(busy: false, failed: true));
        }
        ask = _requestNext;
        _requestNext = false;
        initial = false;
      } while ((_again || ask) && !emit.isDone && !isClosed);
    } finally {
      _pending?.complete();
      _pending = null;
    }
  }

  @override
  Future<void> close() async {
    _openRevision++;
    await _requests?.cancel();
    await _open.close();
    await _changes.cancel();
    _pending?.complete();
    _pending = null;
    return super.close();
  }
}
