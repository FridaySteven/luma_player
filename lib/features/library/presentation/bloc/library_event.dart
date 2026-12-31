part of 'library_bloc.dart';

sealed class LibraryEvent {
  const LibraryEvent();
}

final class _ViewRequest extends LibraryEvent {
  const _ViewRequest();
}

final class _Refresh extends LibraryEvent {
  const _Refresh(this.request, this.initial);
  final bool request;
  final bool initial;
}

final class ChooseLayout extends LibraryEvent {
  const ChooseLayout(this.value);
  final LibraryView value;
}

final class ChangeSort extends LibraryEvent {
  const ChangeSort(this.order);
  final LibraryOrder order;
}

final class SearchVideos extends LibraryEvent {
  const SearchVideos(this.text);
  final String text;
}

final class ImportVideos extends LibraryEvent {
  const ImportVideos();
}

final class DeleteVideos extends LibraryEvent {
  DeleteVideos(Iterable<LocalVideo> selection)
    : videos = List.unmodifiable(selection);
  final List<LocalVideo> videos;
}

final class ForgetPosition extends LibraryEvent {
  const ForgetPosition(this.video);
  final LocalVideo video;
}

final class ReloadProgress extends LibraryEvent {
  const ReloadProgress();
}
