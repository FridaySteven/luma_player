import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/di/service_locator.dart';
import '../../../../app/localization/strings.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_checkbox.dart';
import '../../../../core/widgets/app_confirmation_dialog.dart';
import '../../../../core/widgets/app_lazy_list_status.dart';
import '../../../../core/widgets/app_list_row.dart';
import '../../../../core/widgets/app_refresh_scroll_view.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/luma_controls.dart';
import '../../../../core/widgets/luma_mark.dart';
import '../../domain/local_video.dart';
import '../bloc/library_bloc.dart';
import '../widgets/library_tools.dart';
import '../widgets/video_tiles.dart';

@RoutePage()
final class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => LibraryBloc(getIt<VideoLibrary>(), getIt<ViewingHistory>()),
    child: const LibraryViewBody(),
  );
}

final class LibraryViewBody extends StatefulWidget {
  const LibraryViewBody({super.key});

  @override
  State<LibraryViewBody> createState() => _LibraryViewBodyState();
}

final class _LibraryViewBodyState extends State<LibraryViewBody>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _focus = FocusNode();
  bool _searching = false;
  final _selected = <String, LocalVideo>{};
  bool get _selecting => _selected.isNotEmpty;
  bool _confirming = false;
  bool _playing = false;
  bool _refreshOnReturn = false;
  late final StreamSubscription<VideoQueue> _incoming;
  VideoQueue? _requested;
  bool _closingPlayer = false;

  LibraryBloc get bloc => context.read<LibraryBloc>();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _incoming = bloc.openRequests.listen(_openIncoming);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_incoming.cancel());
    _scroll.dispose();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() => bloc.library.clearThumbnails();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_playing) {
      _refreshOnReturn = true;
      return;
    }
    if (!bloc.state.importing && !bloc.state.deleting) {
      unawaited(bloc.refresh());
    }
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _query(String text) {
    _top();
    bloc.add(SearchVideos(text));
  }

  void _searchMode(bool show) {
    setState(() => _searching = show);
    if (show) {
      _focus.requestFocus();
    } else {
      _focus.unfocus();
      _search.clear();
      _query('');
    }
  }

  Future<void> _add() async {
    final result = await addVideoTools(context, bloc.state.access);
    if (!mounted) return;
    switch (result) {
      case LibraryAction.import:
        bloc.add(const ImportVideos());
      case LibraryAction.request:
        await bloc.refresh(request: true);
      case LibraryAction.refresh:
        await bloc.refresh();
      case null:
        break;
    }
  }

  Future<void> _sort() async {
    final choice = await sortingTools(context, bloc.state.order);
    if (mounted && choice != null) {
      _top();
      bloc.add(ChangeSort(choice));
    }
  }

  Future<void> _play(LocalVideo video, {bool restart = false}) async {
    if (_playing || bloc.state.deleting) return;
    if (_selecting) {
      _toggleSelection(video);
      return;
    }
    final state = bloc.state;
    final index = state.visible.indexWhere((it) => it.id == video.id);
    if (index < 0) return;
    await _showPlayer(
      VideoQueue(state.visible, index, state.history),
      restart: restart,
    );
  }

  Future<void> _openIncoming(VideoQueue queue) async {
    if (_selecting && mounted) setState(_selected.clear);
    _requested = queue;
    if (_closingPlayer || !mounted) return;
    _closingPlayer = true;
    try {
      // Close a previous player or sheet completely before giving a new
      // session the library. Its disposal cancels pending source reads.
      final leaving = <Future<Object?>>[];
      Navigator.of(context).popUntil((route) {
        if (route.isFirst) return true;
        if (route is TransitionRoute) leaving.add(route.completed);
        return false;
      });
      await Future.wait(leaving);
    } finally {
      _closingPlayer = false;
    }
    if (!mounted) return;
    final latest = _requested;
    _requested = null;
    if (latest != null) await _showPlayer(latest);
  }

  Future<void> _showPlayer(VideoQueue queue, {bool restart = false}) async {
    _focus.unfocus();
    _playing = true;
    try {
      await context.router.push<void>(
        PlayerRoute(queue: queue, restart: restart),
      );
    } finally {
      _playing = false;
      if (mounted) {
        if (_refreshOnReturn) {
          _refreshOnReturn = false;
          unawaited(bloc.refresh());
        } else {
          bloc.add(const ReloadProgress());
        }
      }
    }
  }

  Future<void> _more(LocalVideo video) async {
    if (_selecting || bloc.state.deleting || _confirming) return;
    final watch = bloc.state.history[video.id];
    final choice = await videoTools(context, video, watch);
    if (!mounted || choice == null) return;
    switch (choice) {
      case VideoAction.play:
        await _play(video);
      case VideoAction.restart:
        await _play(video, restart: true);
      case VideoAction.forget:
        bloc.add(ForgetPosition(video));
      case VideoAction.details:
        await showVideoDetails(context, video, watch);
      case VideoAction.remove:
        await _delete([video]);
    }
  }

  void _toggleSelection(LocalVideo video) {
    if (_confirming || bloc.state.deleting || bloc.state.importing) return;
    _focus.unfocus();
    setState(() {
      if (_selected.remove(video.id) == null) _selected[video.id] = video;
    });
  }

  Future<void> _delete(Iterable<LocalVideo> selection) async {
    if (_confirming || bloc.state.deleting || bloc.state.importing) return;
    final items = List<LocalVideo>.unmodifiable(selection);
    if (items.isEmpty) return;
    final copies = items.where((v) => v.imported).length;
    final copy = items.length == 1 && copies == 1;
    final s = context.strings;
    final body = copy
        ? s.removeMessage
        : copies == 0
        ? s.deleteOriginals(items.length)
        : copies == items.length
        ? s.deleteCopies
        : s.deleteMixed;
    _confirming = true;
    try {
      final confirmed = await showAppConfirmationDialog(
        context: context,
        title: copy ? s.removeCopy : s.deleteVideosTitle(items.length),
        icon: LucideIcons.trash2,
        message: items.length == 1 ? '${items.single.name}\n\n$body' : body,
        confirmLabel: copy ? s.remove : s.delete,
        cancelLabel: s.cancel,
        isDestructive: true,
      );
      if (mounted && confirmed) bloc.add(DeleteVideos(items));
    } finally {
      _confirming = false;
    }
  }

  Widget _selectionHeader(LibraryState state) {
    final s = context.strings;
    final all =
        state.visible.isNotEmpty &&
        state.visible.every((v) => _selected.containsKey(v.id));
    final blocked = state.deleting || state.importing || state.busy;
    return Row(
      children: [
        ActionIcon(
          LucideIcons.x,
          s.cancel,
          state.deleting ? null : () => setState(_selected.clear),
          key: const Key('cancel-selection'),
        ),
        Expanded(
          child: Text(
            state.deleting
                ? s.deletingVideos
                : s.selectionCount(_selected.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Tooltip(
          message: MaterialLocalizations.of(context).selectAllButtonLabel,
          child: AppCheckbox(
            key: const Key('select-all-videos'),
            value: all,
            onChanged: blocked
                ? null
                : (value) => setState(() {
                    _selected.clear();
                    if (value) {
                      for (final video in state.visible) {
                        _selected[video.id] = video;
                      }
                    }
                  }),
          ),
        ),
        ActionIcon(
          LucideIcons.trash2,
          s.delete,
          blocked ? null : () => _delete(_selected.values),
          key: const Key('delete-selection'),
          color: AppColors.destructive,
        ),
      ],
    );
  }

  Widget _header(LibraryState state) {
    final s = context.strings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(19, 7, 8, 9),
      child: _selecting
          ? _selectionHeader(state)
          : Row(
              children: [
                if (_searching) ...[
                  Expanded(
                    child: AppTextField.search(
                      controller: _search,
                      focusNode: _focus,
                      hint: s.searchVideos,
                      onChanged: _query,
                      clearTooltip: s.clearSearch,
                      textInputAction: TextInputAction.search,
                    ),
                  ),
                  ActionIcon(LucideIcons.x, s.cancel, () => _searchMode(false)),
                ] else ...[
                  const LumaMark(size: 33),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Luma',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 27,
                        letterSpacing: -1.15,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  ActionIcon(
                    LucideIcons.search,
                    s.searchVideos,
                    () => _searchMode(true),
                  ),
                  ActionIcon(
                    LucideIcons.folderPlus,
                    s.importTitle,
                    state.importing ? null : _add,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _empty(LibraryState state) {
    final s = context.strings;
    final noAccess = !state.access.readable;
    final noResults = state.query.isNotEmpty;
    final limited = state.access == LibraryAccess.limited;
    if (state.failed) {
      return AppLazyListStatus(
        type: AppLazyListStatusType.error,
        title: s.libraryError,
        message: s.libraryRetry,
        actionLabel: s.retry,
        onAction: () => bloc.refresh(),
        isActionLoading: state.busy,
      );
    }
    if (noResults) {
      return AppLazyListStatus(
        type: AppLazyListStatusType.emptyList,
        icon: LucideIcons.searchX,
        title: s.noResults,
        message: s.noResultsHelp,
        actionLabel: s.clearSearch,
        onAction: () {
          _search.clear();
          _query('');
        },
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppLazyListStatus(
          type: AppLazyListStatusType.emptyList,
          icon: noAccess ? LucideIcons.library : LucideIcons.clapperboard,
          title: noAccess ? s.allowTitle : s.emptyTitle,
          message: noAccess
              ? s.allowHelp
              : limited
              ? s.limitedAccess
              : s.emptyInfo,
          actionLabel: noAccess
              ? state.access == LibraryAccess.blocked
                    ? s.openSettings
                    : s.allow
              : limited
              ? s.selectMore
              : s.importFiles,
          onAction: () => noAccess || limited
              ? bloc.refresh(request: true)
              : bloc.add(const ImportVideos()),
        ),
        if (noAccess || limited)
          AppButton.outline(
            label: s.importFiles,
            icon: LucideIcons.folderOpen,
            onPressed: state.importing
                ? null
                : () => bloc.add(const ImportVideos()),
          ),
      ],
    );
  }

  Widget _content(LibraryState state, BoxConstraints constraints) {
    final s = context.strings;
    final width = constraints.maxWidth;
    final side = width < 355 ? 14.0 : 20.0;
    final textScale = MediaQuery.textScalerOf(context);
    final gap = 14.0;
    // Keep phone grids two across. Larger windows can show longer titles
    // without squeezing the menu and metadata into very narrow columns.
    final minWidth = textScale.scale(14) > 22
        ? 230
        : width >= 600
        ? 184
        : 132;
    final columns = math.max(
      1,
      math.min(5, ((width - 2 * side + gap) / (minWidth + gap)).floor()),
    );
    final cell = (width - 2 * side - gap * (columns - 1)) / columns;
    final tileHeight =
        cell / 1.62 +
        math.max(
          55,
          17 + textScale.scale(14.5) * 1.28 * 2 + textScale.scale(11.5) * 1.12,
        );
    final grid = state.view == LibraryView.grid;

    Widget tile(BuildContext context, int index) {
      final item = state.visible[index];
      return VideoTile(
        key: ValueKey('video-${item.id}'),
        video: item,
        library: bloc.library,
        point: state.history[item.id],
        grid: grid,
        onTap: () => _play(item),
        onMore: () => _more(item),
        onLongPress: () => _toggleSelection(item),
        selected: _selecting ? _selected.containsKey(item.id) : null,
      );
    }

    return AppRefreshScrollView(
      controller: _scroll,
      onRefresh: () => bloc.refresh(),
      isRefreshing: state.busy,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (state.importing)
          SliverToBoxAdapter(
            child: AppLazyListStatus(
              type: AppLazyListStatusType.loadingMore,
              message: s.importing,
            ),
          ),
        if (state.access != LibraryAccess.full && state.items.isNotEmpty)
          SliverToBoxAdapter(
            child: AppListRow(
              title: state.access == LibraryAccess.limited
                  ? s.limitedAccess
                  : s.manageAccess,
              leading: const Icon(LucideIcons.images, size: 18),
              onTap: () => bloc.refresh(request: true),
            ),
          ),
        if (state.resume case final resume? when !_searching)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 7, side, 13),
            sliver: SliverToBoxAdapter(
              child: ContinueCard(
                video: resume,
                library: bloc.library,
                point: state.history[resume.id]!,
                onTap: () => _play(resume),
                onLongPress: () => _toggleSelection(resume),
                selected: _selecting ? _selected.containsKey(resume.id) : null,
              ),
            ),
          ),
        if (state.items.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 1, side, grid ? 14 : 4),
            sliver: SliverToBoxAdapter(
              child: LibraryToolbar(
                view: state.view,
                searching: state.query.isNotEmpty,
                count: state.query.isNotEmpty
                    ? state.visible.length
                    : state.total,
                onSort: _sort,
                onLayout: (view) {
                  if (view == state.view) return;
                  bloc.add(ChooseLayout(view));
                  if (_scroll.hasClients && _scroll.offset > 0) {
                    final from = _scroll.offset;
                    final ratio =
                        tileHeight / (columns * (width >= 700 ? 119 : 96));
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted || !_scroll.hasClients) return;
                      _scroll.jumpTo(
                        (grid ? from / ratio : from * ratio).clamp(
                          0,
                          _scroll.position.maxScrollExtent,
                        ),
                      );
                    });
                  }
                },
              ),
            ),
          ),
        if (state.failed && state.items.isNotEmpty)
          SliverToBoxAdapter(
            child: AppListRow(
              title: s.libraryError,
              subtitle: s.retry,
              leading: const Icon(LucideIcons.refreshCw),
              onTap: () => bloc.refresh(),
            ),
          ),
        if (state.busy && state.items.isEmpty)
          const SliverPadding(
            padding: EdgeInsets.all(20),
            sliver: SliverToBoxAdapter(child: AppSkeleton.list(itemCount: 5)),
          )
        else if (state.visible.isEmpty)
          SliverLayoutBuilder(
            builder: (context, space) => SliverToBoxAdapter(
              // Constrain only the minimum. With a keyboard open, landscape
              // or large text the message may need more than one viewport.
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0,
                    space.viewportMainAxisExtent - space.precedingScrollExtent,
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: _empty(state),
                  ),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 0, grid ? side : 6, 20),
            sliver: grid
                ? SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: 14,
                      mainAxisExtent: tileHeight,
                    ),
                    itemBuilder: tile,
                    itemCount: state.visible.length,
                  )
                : SliverList.builder(
                    itemBuilder: tile,
                    itemCount: state.visible.length,
                  ),
          ),
        if (state.busy && state.items.isNotEmpty)
          SliverToBoxAdapter(
            child: AppLazyListStatus(
              type: AppLazyListStatusType.loadingMore,
              message: s.loadingVideos,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<LibraryBloc, LibraryState>(
    listener: (context, state) {
      // An in-progress paginated scan may temporarily omit selected items.
      // A completed scan must never transfer a check to a replacement file.
      if (_selecting && !state.busy && !state.failed) {
        final current = {for (final video in state.visible) video.id: video};
        _selected.removeWhere(
          (id, video) => current[id]?.sameFile(video) != true,
        );
      }
      if (state.notice == null) return;
      final s = context.strings;
      AppToast.show(
        context,
        switch (state.notice!) {
          LibraryNotice.importFailed => s.failedImport,
          LibraryNotice.historyFailed => s.failedHistory,
          LibraryNotice.settingsFailed => s.failedSettings,
          LibraryNotice.removeFailed => s.failedRemove,
          LibraryNotice.removePartial => s.deletedApproved,
        },
        type: state.notice == LibraryNotice.removePartial
            ? AppToastType.success
            : AppToastType.error,
      );
    },
    builder: (context, state) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: !_searching && !_selecting && !state.deleting,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || state.deleting) return;
          if (_selecting) {
            setState(_selected.clear);
          } else if (_searching) {
            _searchMode(false);
          }
        },
        child: AbsorbPointer(
          absorbing: state.deleting,
          child: Scaffold(
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    children: [
                      _header(state),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => _content(state, box),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
