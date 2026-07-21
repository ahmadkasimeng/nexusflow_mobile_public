import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/core/services/app_firebase_initializer.dart';
import 'package:nexusflow_mobile/core/theme/data/datasources/theme_preferences_local_data_source.dart';
import 'package:nexusflow_mobile/core/theme/data/repositories/theme_preferences_repository_impl.dart';
import 'package:nexusflow_mobile/core/theme/domain/repositories/theme_preferences_repository.dart';
import 'package:nexusflow_mobile/core/theme/domain/usecases/get_theme_mode.dart';
import 'package:nexusflow_mobile/core/theme/domain/usecases/save_theme_mode.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/theme_notifier.dart';
import 'package:nexusflow_mobile/core/update/google_play_update_gate.dart';
import 'package:nexusflow_mobile/core/update/startup_connectivity_checker.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/di/init_dashboard.dart';
import 'package:nexusflow_mobile/di/init_auth.dart';
import 'package:nexusflow_mobile/di/init_flows.dart';
import 'package:nexusflow_mobile/di/init_devices.dart';
import 'package:nexusflow_mobile/di/init_blueprint.dart';
import 'package:nexusflow_mobile/di/init_notifications.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final serviceLocator = GetIt.instance;

Future<void> initDependencies() async {
  await _initCore();
  await initAuth(serviceLocator);
  initFlows(serviceLocator);
  initDashboard(serviceLocator);
  initBlueprint(serviceLocator);
  initDevices(serviceLocator);
  initNotifications(serviceLocator);
}

Future<void> _initCore() async {
  final packageInfo = await PackageInfo.fromPlatform();
  final sharedPreferences = await SharedPreferences.getInstance();
  serviceLocator.registerLazySingleton<PackageInfo>(() => packageInfo);
  serviceLocator.registerLazySingleton<SharedPreferences>(
    () => sharedPreferences,
  );
  serviceLocator.registerLazySingleton<StartupConnectivityChecker>(
    () => SocketStartupConnectivityChecker(
      apiEndpoint: Uri.parse(
        serviceLocator<String>(instanceName: 'api_base_url'),
      ),
    ),
  );
  serviceLocator.registerLazySingleton<NativeInAppUpdateClient>(
    () => InAppUpdatePluginClient(),
  );
  serviceLocator.registerLazySingleton<AppStoreLauncher>(
    () => UrlLauncherAppStoreLauncher(),
  );
  serviceLocator.registerLazySingleton<GooglePlayUpdateGate>(
    () => GooglePlayUpdateGate(
      packageInfo: serviceLocator<PackageInfo>(),
      inAppUpdateClient: serviceLocator<NativeInAppUpdateClient>(),
      storeLauncher: serviceLocator<AppStoreLauncher>(),
    ),
  );
  serviceLocator.registerLazySingleton<ThemePreferencesLocalDataSource>(
    () => ThemePreferencesLocalDataSourceImpl(
      serviceLocator<SharedPreferences>(),
    ),
  );
  serviceLocator.registerLazySingleton<ThemePreferencesRepository>(
    () => ThemePreferencesRepositoryImpl(
      serviceLocator<ThemePreferencesLocalDataSource>(),
    ),
  );
  serviceLocator.registerLazySingleton<GetThemeMode>(
    () => GetThemeMode(serviceLocator<ThemePreferencesRepository>()),
  );
  serviceLocator.registerLazySingleton<SaveThemeMode>(
    () => SaveThemeMode(serviceLocator<ThemePreferencesRepository>()),
  );
  await themeNotifier.initialize(
    getThemeMode: serviceLocator<GetThemeMode>(),
    saveThemeMode: serviceLocator<SaveThemeMode>(),
  );
  AppLogger.i("Package Name: ${packageInfo.packageName}");
  await AppFirebaseInitializer.initialize();
}

Future<void> printPackageName() async {
  PackageInfo packageInfo = await PackageInfo.fromPlatform();

  String packageName = packageInfo.packageName;

  AppLogger.i("Package Name: $packageName");
}
