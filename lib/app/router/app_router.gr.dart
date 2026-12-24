// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

part of 'app_router.dart';

/// generated route for
/// [LibraryPage]
class LibraryRoute extends PageRouteInfo<void> {
  const LibraryRoute({List<PageRouteInfo>? children})
    : super(LibraryRoute.name, initialChildren: children);

  static const String name = 'LibraryRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      return const LibraryPage();
    },
  );
}

/// generated route for
/// [PlayerPage]
class PlayerRoute extends PageRouteInfo<PlayerRouteArgs> {
  PlayerRoute({
    required VideoQueue queue,
    bool restart = false,
    Key? key,
    List<PageRouteInfo>? children,
  }) : super(
         PlayerRoute.name,
         args: PlayerRouteArgs(queue: queue, restart: restart, key: key),
         initialChildren: children,
       );

  static const String name = 'PlayerRoute';

  static PageInfo page = PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PlayerRouteArgs>();
      return PlayerPage(
        queue: args.queue,
        restart: args.restart,
        key: args.key,
      );
    },
  );
}

class PlayerRouteArgs {
  const PlayerRouteArgs({required this.queue, this.restart = false, this.key});

  final VideoQueue queue;

  final bool restart;

  final Key? key;

  @override
  String toString() {
    return 'PlayerRouteArgs{queue: $queue, restart: $restart, key: $key}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PlayerRouteArgs) return false;
    return queue == other.queue && restart == other.restart && key == other.key;
  }

  @override
  int get hashCode => queue.hashCode ^ restart.hashCode ^ key.hashCode;
}
