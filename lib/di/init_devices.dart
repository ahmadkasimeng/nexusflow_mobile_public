import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/features/devices/data/datasources/device_remote_data_sources.dart';
import 'package:nexusflow_mobile/features/devices/data/repositories/device_repository_impl.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/devices_usecases.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';

void initDevices(GetIt serviceLocator) {
  serviceLocator
    // Data Sources & Repositories
    ..registerLazySingleton<DeviceRemoteDataSource>(
      () => DeviceRemoteDataSourceImpl(
        serviceLocator<Dio>(),
        serviceLocator<MqttGateway>(),
      ),
    )
    ..registerLazySingleton<DeviceRepository>(
      () => DeviceRepositoryImpl(
        remoteDataSource: serviceLocator<DeviceRemoteDataSource>(),
      ),
    )
    ..registerFactory(
      () => SubscribeToDeviceMetrics(serviceLocator<DeviceRepository>()),
    )
    // Use Cases
    ..registerFactory(() => GetDevices(serviceLocator<DeviceRepository>()))
    ..registerFactory(() => GetDeviceStatus(serviceLocator<DeviceRepository>()))
    ..registerFactory(
      () => SubscribeToDeviceStatus(serviceLocator<DeviceRepository>()),
    )
    ..registerFactory(
      () => LinkFlowToDevice(serviceLocator<DeviceRepository>()),
    )
    ..registerFactory(
      () => UnlinkFlowFromDevice(serviceLocator<DeviceRepository>()),
    )
    ..registerFactory(() => DeleteDevice(serviceLocator<DeviceRepository>()))
    ..registerFactory(() => ResetDeviceWifi(serviceLocator<DeviceRepository>()))
    // DeviceBloc
    ..registerFactory(
      () => DeviceBloc(
        getDevices: serviceLocator<GetDevices>(),
        getDeviceStatus: serviceLocator<GetDeviceStatus>(),
        subscribeToDeviceStatus: serviceLocator<SubscribeToDeviceStatus>(),
        mqttConnectionBloc: serviceLocator<MqttConnectionBloc>(),
        subscribeToDeviceMetrics: serviceLocator<SubscribeToDeviceMetrics>(),
        linkFlowToDevice: serviceLocator<LinkFlowToDevice>(),
        unlinkFlowFromDevice: serviceLocator<UnlinkFlowFromDevice>(),
        deleteDevice: serviceLocator<DeleteDevice>(),
        resetDeviceWifi: serviceLocator<ResetDeviceWifi>(),
      ),
    );
}
