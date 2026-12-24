import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:toastification/toastification.dart';

import '../core/config/app_config.dart';
import '../core/connectivity/internet_cubit.dart';
import '../core/connectivity/internet_status_banner.dart';
import '../core/widgets/app_status_bar_scroll_to_top.dart';
import '../app/di/service_locator.dart';
import '../app/localization/generated/app_localizations.dart';
import '../app/localization/locale_cubit.dart';
import 'demo_router.dart';
import 'l10n/demo_localizations.dart';
import '../app/router/swipe_back_cubit.dart';
import '../app/router/swipe_back_settings.dart';
import '../app/theme/app_theme.dart';
import '../app/theme/theme_cubit.dart';

final class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

final class _DemoAppState extends State<DemoApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(getIt<InternetCubit>().checkNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = getIt<AppConfig>();
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: getIt<LocaleCubit>()),
        BlocProvider.value(value: getIt<ThemeCubit>()),
        BlocProvider.value(value: getIt<InternetCubit>()),
        BlocProvider.value(value: getIt<SwipeBackCubit>()),
      ],
      child: BlocBuilder<LocaleCubit, LocaleState>(
        builder: (context, locale) => BlocBuilder<ThemeCubit, ThemeState>(
          builder: (context, theme) => ToastificationWrapper(
            child: MaterialApp.router(
              title: config.appName,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: theme.themeMode,
              locale: locale.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                DemoLocalizations.delegate,
                ...AppLocalizations.localizationsDelegates,
              ],
              routerConfig: getIt<DemoRouter>().config(),
              builder: (context, child) => InternetStatusBannerGate(
                enabled: config.enableInternetStatusBanner,
                child: BlocBuilder<SwipeBackCubit, SwipeBackStyle>(
                  builder: (context, style) => SwipeBackSettings(
                    style: style,
                    child: AppStatusBarScrollToTop(
                      child: child ?? const SizedBox.shrink(),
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
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies(AppConfig.fromEnvironment());
  getIt.registerSingleton(DemoRouter(), dispose: (r) => r.dispose());
  runApp(const DemoApp());
}
