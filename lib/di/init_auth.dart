import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/device_identity/data/datasources/device_identity_local_data_source.dart';
import 'package:nexusflow_mobile/core/device_identity/data/repositories/device_identity_repository_impl.dart';
import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';
import 'package:nexusflow_mobile/core/domain/usecases/forget_password.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_soft_logout.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/verification_remote_data_source.dart';
import 'package:nexusflow_mobile/features/auth/data/interceptors/authenticated_bearer_interceptor.dart';
import 'package:nexusflow_mobile/features/auth/data/interceptors/session_dispatch_guard_interceptor.dart';
import 'package:nexusflow_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:nexusflow_mobile/features/auth/data/repositories/verification_repository_impl.dart';
import 'package:nexusflow_mobile/features/auth/domain/repositories/verification_repository.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:nexusflow_mobile/features/auth/domain/usecases/reset_password.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/esp32_provisioning_data_source.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/esp32_provisioning_data_source_impl.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/provisioning_backend_data_source.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/provisioning_backend_data_source_impl.dart';
import 'package:nexusflow_mobile/features/provisioning/data/repositories/provisioning_repository_impl.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/usecases/provisioning_usecases.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/ap_provisioning_cubit.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/manual_device_registration_cubit.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/network/internet_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/network/legacy_cookie_migrator.dart';
import 'package:nexusflow_mobile/core/network/no_internet_interceptor.dart';
import 'package:nexusflow_mobile/core/network/csrf_interceptor.dart';
import 'package:nexusflow_mobile/core/network/secure_cookie_storage.dart';
import 'package:nexusflow_mobile/core/network/token_refresh_interceptor.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';

Future<void> initAuth(GetIt serviceLocator) async {
  final secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      migrateOnAlgorithmChange: true,
      migrateWithBackup: true,
    ),
  );
  serviceLocator.registerLazySingleton(() => secureStorage);
  _initDeviceIdentity(serviceLocator);

  final bool savedLocalMode =
      await secureStorage.read(key: ServerConfigStorageKeys.localMode) ==
      'true';
  final String? savedBaseUrl = await secureStorage.read(
    key: ServerConfigStorageKeys.customBaseUrl,
  );
  var isLocalMode = savedLocalMode && AppEnvironment.allowInsecureLocalMode;
  var baseUrl = AppEnvironment.apiBaseUrl;

  if (savedLocalMode && !AppEnvironment.allowInsecureLocalMode) {
    AppLogger.w(
      'Ignoring saved local server settings because insecure local mode is '
      'disabled for this build.',
    );
  } else if (isLocalMode) {
    try {
      baseUrl = AppEnvironment.resolveApiBaseUrl(
        useLocalServer: true,
        customBaseUrl: savedBaseUrl,
      );
    } on FormatException catch (error) {
      AppLogger.w(
        'Ignoring invalid saved local server settings: ${error.message}',
      );
      isLocalMode = false;
    }
  }

  serviceLocator.registerLazySingleton<bool>(
    () => isLocalMode,
    instanceName: 'is_local_mode',
  );
  serviceLocator.registerLazySingleton<String>(
    () => baseUrl,
    instanceName: 'api_base_url',
  );
  final probeEndpoint = _extractConnectivityProbeEndpoint(baseUrl);
  serviceLocator.registerLazySingleton(
    () => InternetConnectivityMonitor(
      probeHost: probeEndpoint.host,
      probePort: probeEndpoint.port,
    ),
  );

  // Refresh cookies are credentials. Persist them through the platform secure
  // store, honor server expiry, and migrate away from the former plaintext
  // application-documents directory.
  final appDocDir = await getApplicationDocumentsDirectory();
  final cookieJar = PersistCookieJar(
    ignoreExpires: false,
    storage: SecureCookieStorage(secureStorage),
  );
  final legacyCookieDirectory = Directory(
    '${appDocDir.path}${Platform.pathSeparator}.cookies',
  );
  try {
    await LegacyCookieMigrator.migrate(
      legacyDirectory: legacyCookieDirectory,
      backendOrigin: Uri.parse(baseUrl),
      destination: cookieJar,
    );
  } catch (_) {
    AppLogger.w(
      'Legacy session cookies could not be migrated and will be cleared.',
    );
    try {
      if (await legacyCookieDirectory.exists()) {
        await legacyCookieDirectory.delete(recursive: true);
      }
    } catch (_) {
      AppLogger.w('Legacy session-cookie cleanup could not be completed.');
    }
  }
  serviceLocator.registerLazySingleton<PersistCookieJar>(() => cookieJar);

  // ── Auth local data source (token and session store) ────────────────────
  final authLocalDataSource = AuthLocalDataSourceImpl(secureStorage, cookieJar);
  await authLocalDataSource.bindSessionToOrigin(baseUrl);
  serviceLocator.registerLazySingleton<AuthLocalDataSource>(
    () => authLocalDataSource,
  );

  // ── Dio ─────────────────────────────────────────────────────────────────
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  dio.interceptors.add(
    NoInternetInterceptor(
      connectivityMonitor: serviceLocator<InternetConnectivityMonitor>(),
    ),
  );

  final csrfTokenManager = CsrfTokenManager(
    sourceDio: dio,
    cookieJar: cookieJar,
  );
  serviceLocator.registerLazySingleton<CsrfTokenManager>(
    () => csrfTokenManager,
  );
  // Capture the authenticated session before any asynchronous CSRF work. Both
  // interceptors preserve and validate the same non-secret lease on retries.
  dio.interceptors.add(
    AuthenticatedBearerInterceptor(localDataSource: authLocalDataSource),
  );
  dio.interceptors.add(
    CsrfInterceptor(
      dio: dio,
      manager: csrfTokenManager,
      isSessionStampCurrent: (stamp) =>
          stamp is SessionWriteLease &&
          authLocalDataSource.isSessionWriteLeaseCurrent(stamp),
    ),
  );

  // Attach Cookie Manager after CSRF so newly bootstrapped CSRF cookies can be
  // attached to the same unsafe request.
  dio.interceptors.add(CookieManager(cookieJar));
  dio.interceptors.add(
    SessionDispatchGuardInterceptor(localDataSource: authLocalDataSource),
  );

  // Token-refresh interceptor: on 401, use a Completer-based lock so that
  // only one refresh attempt flies at a time and all other waiting requests
  // simply resume once the gate opens.
  dio.interceptors.add(
    TokenRefreshInterceptor(
      dio: dio,
      localDataSource: authLocalDataSource,
      authRepository: () => serviceLocator<AuthRepository>(),
      onSessionInvalidated: (reason) => serviceLocator<AuthBloc>().add(
        AuthSessionInvalidated(reason: reason),
      ),
    ),
  );

  // DIO REGISTRATION HERE.
  serviceLocator.registerLazySingleton(() => dio);

  serviceLocator.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(serviceLocator()),
  );

  serviceLocator.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      serviceLocator<AuthRemoteDataSource>(),
      serviceLocator<AuthLocalDataSource>(),
      serviceLocator<NotificationSessionLifecycle>(),
      csrfTokenManager: serviceLocator<CsrfTokenManager>(),
    ),
  );

  serviceLocator.registerFactory(() => UserSignUpUseCase(serviceLocator()));
  serviceLocator.registerFactory(() => UserLoginUseCase(serviceLocator()));
  serviceLocator.registerFactory(() => CurrentUserUseCase(serviceLocator()));
  serviceLocator.registerFactory(
    () => UserLogoutUseCase(
      authRepository: serviceLocator<AuthRepository>(),
      deviceIdentityRepository: serviceLocator<DeviceIdentityRepository>(),
    ),
  );
  serviceLocator.registerFactory(() => UserSoftLogoutUseCase(serviceLocator()));
  serviceLocator.registerFactory(() => GenerateOtp(serviceLocator()));
  serviceLocator.registerFactory(() => VerifyOtp(serviceLocator()));
  serviceLocator.registerFactory(() => ResetPasswordUseCase(serviceLocator()));
  serviceLocator.registerFactory(() => ForgotPassword(serviceLocator()));

  serviceLocator.registerLazySingleton(
    () => AuthBloc(
      userSignUp: serviceLocator(),
      userLogin: serviceLocator(),
      currentUser: serviceLocator(),
      userLogout: serviceLocator(),
      userSoftLogout: serviceLocator(),
      resetpassword: serviceLocator(),
      forgotPassword: serviceLocator(),
    ),
  );

  _initProvisioning(serviceLocator);
  _initVerification(serviceLocator);
  _initSettings(serviceLocator);
}

({String host, int port}) _extractConnectivityProbeEndpoint(String baseUrl) {
  final uri = Uri.parse(baseUrl);
  final defaultPort = uri.scheme == 'https' ? 443 : 80;
  return (host: uri.host, port: uri.hasPort ? uri.port : defaultPort);
}

void _initDeviceIdentity(GetIt serviceLocator) {
  serviceLocator
    ..registerLazySingleton<DeviceIdentityLocalDataSource>(
      () => DeviceIdentityLocalDataSourceImpl(
        serviceLocator<FlutterSecureStorage>(),
      ),
    )
    ..registerLazySingleton<DeviceIdentityRepository>(
      () => DeviceIdentityRepositoryImpl(
        serviceLocator<DeviceIdentityLocalDataSource>(),
      ),
    );
}

void _initProvisioning(GetIt serviceLocator) {
  serviceLocator.registerLazySingleton(() => NetworkInfo());

  serviceLocator
    ..registerFactory<ProvisioningBackendDataSource>(
      () => ProvisioningBackendDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerFactory<Esp32ProvisioningDataSource>(
      Esp32ProvisioningDataSourceImpl.new,
    )
    ..registerFactory<ProvisioningRepository>(
      () => ProvisioningRepositoryImpl(
        serviceLocator<ProvisioningBackendDataSource>(),
        serviceLocator<Esp32ProvisioningDataSource>(),
        serviceLocator<NetworkInfo>(),
      ),
    )
    ..registerFactory(() => GetCurrentWifiSSID(serviceLocator()))
    ..registerFactory(() => GetDeviceRegistrationCode(serviceLocator()))
    ..registerFactory(() => ProvisionDevice(serviceLocator()))
    ..registerFactory(() => RegisterDeviceManually(serviceLocator()))
    ..registerFactory(
      () => ApProvisioningCubit(
        getCurrentWifiSSID: serviceLocator(),
        getDeviceRegistrationCode: serviceLocator(),
        provisionDevice: serviceLocator(),
        mqttConnectionManager: serviceLocator<MqttConnectionManager>(),
      ),
    )
    ..registerFactory(
      () => ManualDeviceRegistrationCubit(
        registerDeviceManually: serviceLocator(),
      ),
    );
}

void _initVerification(GetIt serviceLocator) {
  serviceLocator
    ..registerLazySingleton<VerificationRemoteDataSource>(
      () => VerificationRemoteDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerLazySingleton<VerificationRepository>(
      () => VerificationRepositoryImpl(serviceLocator()),
    );
}

void _initSettings(GetIt serviceLocator) {
  serviceLocator.registerFactory(
    () => SettingsCubit(
      generateOtp: serviceLocator(),
      verifyOtp: serviceLocator(),
      forgotPassword: serviceLocator(),
    ),
  );
}
