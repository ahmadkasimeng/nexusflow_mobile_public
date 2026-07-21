import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';
import 'package:nexusflow_mobile/core/notifications/domain/facades/iot_module_notification_settings_facade.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/push_device_registration_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/repositories/push_device_registration_repository_impl.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_local_store.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_session_lifecycle_impl.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_device_registration_repository.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_notification_token_provider.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';
import 'package:nexusflow_mobile/core/notifications/domain/usecases/register_push_device.dart';
import 'package:nexusflow_mobile/features/notifications/data/repositories/notification_history_repository_impl.dart';
import 'package:nexusflow_mobile/features/notifications/data/datasources/alert_settings_remote_data_source.dart';
import 'package:nexusflow_mobile/features/notifications/data/repositories/alert_settings_repository_impl.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/alert_settings_repository.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/alert_settings_usecases.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/get_notification_history.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/mark_notification_handled.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_policies/alert_policies_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_settings/alert_settings_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/facades/iot_module_notification_settings_facade_impl.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_bloc.dart';

void initNotifications(GetIt serviceLocator) {
  serviceLocator
    ..registerLazySingleton<LocalNotificationService>(
      () => LocalNotificationService(),
    )
    ..registerLazySingleton<NotificationLocalStore>(
      () => NotificationLocalStore(),
    )
    ..registerLazySingleton<NotificationRemoteDataSource>(
      () => NotificationRemoteDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerLazySingleton<NotificationSyncService>(
      () => NotificationSyncService(
        localStore: serviceLocator<NotificationLocalStore>(),
        remoteDataSource: serviceLocator<NotificationRemoteDataSource>(),
      ),
    )
    ..registerLazySingleton<NotificationHistoryRepository>(
      () => NotificationHistoryRepositoryImpl(
        serviceLocator<NotificationRemoteDataSource>(),
      ),
    )
    ..registerLazySingleton<AlertSettingsRemoteDataSource>(
      () => AlertSettingsRemoteDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerLazySingleton<AlertSettingsRepository>(
      () => AlertSettingsRepositoryImpl(
        serviceLocator<AlertSettingsRemoteDataSource>(),
      ),
    )
    ..registerFactory(
      () => GetNotificationHistory(
        serviceLocator<NotificationHistoryRepository>(),
      ),
    )
    ..registerFactory(
      () => MarkNotificationHandled(
        serviceLocator<NotificationHistoryRepository>(),
      ),
    )
    ..registerFactory(
      () => GetAlertPolicies(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => UpsertAlertPolicies(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => DeleteAlertPolicy(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => GetAlertRules(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => CreateAlertRule(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => UpdateAlertRule(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => DeleteAlertRule(serviceLocator<AlertSettingsRepository>()),
    )
    ..registerFactory(
      () => AlertSettingsCubit(
        getAlertPolicies: serviceLocator<GetAlertPolicies>(),
        getAlertRules: serviceLocator<GetAlertRules>(),
        createAlertRule: serviceLocator<CreateAlertRule>(),
        updateAlertRule: serviceLocator<UpdateAlertRule>(),
        deleteAlertRule: serviceLocator<DeleteAlertRule>(),
      ),
    )
    ..registerFactory(
      () => AlertPoliciesCubit(
        getAlertPolicies: serviceLocator<GetAlertPolicies>(),
        upsertAlertPolicies: serviceLocator<UpsertAlertPolicies>(),
        deleteAlertPolicy: serviceLocator<DeleteAlertPolicy>(),
      ),
    )
    ..registerLazySingleton<IotModuleNotificationSettingsFacade>(
      () => IotModuleNotificationSettingsFacadeImpl(
        createCubit: () => serviceLocator<AlertSettingsCubit>(),
      ),
    )
    ..registerFactory(
      () => NotificationHistoryBloc(
        getNotificationHistory: serviceLocator<GetNotificationHistory>(),
        markNotificationHandled: serviceLocator<MarkNotificationHandled>(),
      ),
    )
    ..registerLazySingleton<PushNotificationService>(
      () => PushNotificationService(
        localNotificationService: serviceLocator<LocalNotificationService>(),
        notificationSyncService: serviceLocator<NotificationSyncService>(),
      ),
    )
    ..registerLazySingleton<PushNotificationTokenProvider>(
      () => serviceLocator<PushNotificationService>(),
    )
    ..registerLazySingleton<NotificationSessionLifecycle>(
      () => NotificationSessionLifecycleImpl(
        notificationSyncService: serviceLocator<NotificationSyncService>(),
        pushNotificationService: serviceLocator<PushNotificationService>(),
        localNotificationService: serviceLocator<LocalNotificationService>(),
      ),
    )
    ..registerLazySingleton<PushDeviceRegistrationRemoteDataSource>(
      () => PushDeviceRegistrationRemoteDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerLazySingleton<PushDeviceRegistrationRepository>(
      () => PushDeviceRegistrationRepositoryImpl(
        serviceLocator<PushDeviceRegistrationRemoteDataSource>(),
      ),
    )
    ..registerFactory(
      () => RegisterPushDevice(
        registrationRepository:
            serviceLocator<PushDeviceRegistrationRepository>(),
        deviceIdentityRepository: serviceLocator<DeviceIdentityRepository>(),
        tokenProvider: serviceLocator<PushNotificationTokenProvider>(),
        packageInfo: serviceLocator<PackageInfo>(),
      ),
    );
}
