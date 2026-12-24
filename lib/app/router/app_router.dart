import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

import '../../features/library/presentation/screens/library_page.dart';
import '../../features/player/presentation/screens/player_page.dart';
import '../../features/library/domain/local_video.dart';
import 'interactive_slide_push.dart';

part 'app_router.gr.dart';

@AutoRouterConfig(
  generateForDir: ['lib/features'],
  replaceInRouteName: 'Page,Route',
)
final class AppRouter extends RootStackRouter {
  // AutoRoute's material_ui routes read a separate theme. Flutter's Material
  // route adapter keeps AppTheme's swipe transitions active in every stack.
  @override
  RouteType get defaultRouteType =>
      RouteType.custom(customRouteBuilder: _buildAppRoute);

  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: LibraryRoute.page, path: '/', initial: true),
    AutoRoute(page: PlayerRoute.page, path: '/play'),
    RedirectRoute(path: '*', redirectTo: '/'),
  ];
}

Route<T> _buildAppRoute<T>(
  BuildContext context,
  Widget child,
  AutoRoutePage<T> page,
) => InteractiveSlidePushRoute<T>(page: page, child: child);
