import 'package:flutter/widgets.dart';

import 'app/di/service_locator.dart';
import 'app/luma_app.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies(AppConfig.fromEnvironment());
  runApp(const LumaApp());
}
