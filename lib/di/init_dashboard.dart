import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/core/network/mqtt_app_lifecycle_monitor.dart';
import 'package:nexusflow_mobile/core/network/mqtt_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/network/internet_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/features/home/presentation/bloc/dashboard_cubit.dart';
import 'package:nexusflow_mobile/features/home/presentation/cubit/home_overview_cubit.dart';
import 'package:nexusflow_mobile/features/iot_modules/data/datasources/iot_modules_remote_data_source.dart';
import 'package:nexusflow_mobile/features/iot_modules/data/repositories/iot_modules_repository_impl.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/publish_module_command.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/set_module_skip_logic.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/subscribe_module_data.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';

void initDashboard(GetIt serviceLocator) {
  final resolvedBaseUrl = serviceLocator<String>(instanceName: 'api_base_url');
  final isLocalMode = serviceLocator<bool>(instanceName: 'is_local_mode');
  if (isLocalMode && !AppEnvironment.allowInsecureLocalMode) {
    throw StateError('Insecure MQTT is disabled for this build.');
  }
  final mqttHost = _extractMqttHost(resolvedBaseUrl);
  // MQTT Service (low-level client wrapper)
  serviceLocator.registerLazySingleton(
    () => MqttService(host: mqttHost, isSecureConnection: !isLocalMode),
  );

  serviceLocator.registerLazySingleton(
    () => MqttConnectionManager(
      mqttService: serviceLocator<MqttService>(),
      currentUserUseCase: serviceLocator(),
    ),
  );

  serviceLocator.registerLazySingleton<MqttGateway>(
    () => MqttGatewayImpl(
      mqttService: serviceLocator<MqttService>(),
      connectionManager: serviceLocator<MqttConnectionManager>(),
    ),
  );

  serviceLocator.registerLazySingleton(
    () => MqttConnectivityMonitor(
      connectionManager: serviceLocator<MqttConnectionManager>(),
      internetConnectivityMonitor:
          serviceLocator<InternetConnectivityMonitor>(),
    ),
  );
  serviceLocator.registerLazySingleton(
    () => MqttAppLifecycleMonitor(
      connectionManager: serviceLocator<MqttConnectionManager>(),
    ),
  );

  // Global MQTT Connection BLoC (UI-facing connection state)
  serviceLocator.registerLazySingleton(
    () => MqttConnectionBloc(
      connectionManager: serviceLocator<MqttConnectionManager>(),
    ),
  );

  serviceLocator
    ..registerFactory<DashboardRemoteDataSource>(
      () => DashboardRemoteDataSourceImpl(
        serviceLocator<Dio>(),
        serviceLocator<MqttGateway>(),
      ),
    )
    ..registerFactory<IoTModulesRepository>(
      () => IoTModulesRepositoryImpl(serviceLocator()),
    )
    ..registerFactory(() => SubscribeModuleData(serviceLocator()))
    ..registerFactory(() => PublishModuleCommand(serviceLocator()))
    ..registerFactory(() => SetModuleSkipLogic(serviceLocator()))
    ..registerFactory(() => DashboardCubit())
    ..registerFactory(
      () => HomeOverviewCubit(
        flowsRepository: serviceLocator(),
        deviceRepository: serviceLocator(),
        notificationHistoryRepository: serviceLocator(),
      ),
    )
    ..registerFactory(
      () => IoTModulesBloc(
        repository: serviceLocator(),
        mqttConnectionBloc: serviceLocator<MqttConnectionBloc>(),
        mqttConnectionManager: serviceLocator<MqttConnectionManager>(),
        subscribeModuleData: serviceLocator<SubscribeModuleData>(),
        publishModuleCommand: serviceLocator<PublishModuleCommand>(),
        setModuleSkipLogic: serviceLocator<SetModuleSkipLogic>(),
      ),
    );
}

String _extractMqttHost(String baseUrl) {
  return Uri.parse(baseUrl).host;
}
