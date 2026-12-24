import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

import 'component_gallery/presentation/screens/component_gallery_page.dart';
import 'component_gallery/presentation/screens/gallery_navigation_pages.dart';
import 'home/presentation/screens/home_page.dart';
import 'settings/presentation/screens/settings_page.dart';
import '../app/router/interactive_slide_push.dart';

part 'demo_router.gr.dart';

@AutoRouterConfig(generateForDir: ['lib/demo'], replaceInRouteName: 'Page,Route')
final class DemoRouter extends RootStackRouter {
  // AutoRoute's material_ui routes read a separate theme. Flutter's Material
  // route adapter keeps AppTheme's swipe transitions active in every stack.
  @override
  RouteType get defaultRouteType =>
      RouteType.custom(customRouteBuilder: _buildAppRoute);

  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: HomeRoute.page, path: '/home'),
    AutoRoute(page: SettingsRoute.page, path: '/settings'),
    AutoRoute(page: ComponentGalleryRoute.page, path: '/', initial: true),
    AutoRoute(
      page: GalleryTabShellRoute.page,
      path: '/components/navigation',
      children: [
        AutoRoute(
          page: GalleryFirstTabRoute.page,
          path: 'first',
          initial: true,
          children: [
            AutoRoute(
              page: GalleryFirstTabRootRoute.page,
              path: '',
              initial: true,
            ),
            AutoRoute(page: GalleryNavigationDetailRoute.page, path: 'detail'),
          ],
        ),
        AutoRoute(
          page: GallerySecondTabRoute.page,
          path: 'second',
          children: [
            AutoRoute(
              page: GallerySecondTabRootRoute.page,
              path: '',
              initial: true,
            ),
            AutoRoute(page: GalleryNavigationDetailRoute.page, path: 'detail'),
          ],
        ),
      ],
    ),
    RedirectRoute(path: '*', redirectTo: '/'),
  ];
}

Route<T> _buildAppRoute<T>(
  BuildContext context,
  Widget child,
  AutoRoutePage<T> page,
) => InteractiveSlidePushRoute<T>(page: page, child: child);
