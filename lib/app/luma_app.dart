import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import '../core/config/app_config.dart';
import '../core/widgets/app_status_bar_scroll_to_top.dart';
import '../core/widgets/orientation_host.dart';
import 'di/service_locator.dart';
import 'localization/generated/app_localizations.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

final class LumaApp extends StatelessWidget {
  const LumaApp({super.key});

  @override
  Widget build(BuildContext context) => ToastificationWrapper(
    child: MaterialApp.router(
      title: getIt<AppConfig>().appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: getIt<AppRouter>().config(),
      builder: (context, child) => AppStatusBarScrollToTop(
        child: OrientationHost(child: child ?? const SizedBox.shrink()),
      ),
    ),
  );
}
