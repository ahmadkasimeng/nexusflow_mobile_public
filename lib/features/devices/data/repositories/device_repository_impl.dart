import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/devices/data/datasources/device_remote_data_sources.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';

import '../../domain/repositories/device_repository.dart';

class DeviceRepositoryImpl implements DeviceRepository {
  final DeviceRemoteDataSource remoteDataSource;

  DeviceRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, PaginatedResult<Device>>> getDevicesPage(
    PaginationQuery query,
  ) async {
    try {
      final result = await remoteDataSource.getDevicesPage(query);
      return Right(result);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, DeviceStatus>> getDeviceStatus(String deviceId) async {
    try {
      final status = await remoteDataSource.getDeviceStatus(deviceId);
      return Right(status);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Stream<Either<Failure, DeviceStatus>> subscribeToDeviceStatus(
    String deviceId,
    String statusTopic,
  ) async* {
    try {
      await for (final status in remoteDataSource.subscribeToDeviceStatus(
        deviceId,
        statusTopic,
      )) {
        yield Right(status);
      }
    } on ServerException catch (e) {
      yield Left(Failure(e.message));
    } catch (e) {
      yield Left(Failure('An unexpected error occurred: ${e.toString()}'));
    }
  }

  @override
  Stream<Either<Failure, DeviceMetrics>> subscribeToDeviceMetrics(
    String macAddress,
    String metricsTopic,
  ) async* {
    try {
      await for (final metrics in remoteDataSource.subscribeToDeviceMetrics(
        macAddress,
        metricsTopic,
      )) {
        yield Right(metrics);
      }
    } on ServerException catch (e) {
      yield Left(Failure(e.message));
    } catch (e) {
      yield Left(Failure('An unexpected error occurred: ${e.toString()}'));
    }
  }

  @override
  Future<void> unsubscribeAll() async {}

  @override
  Future<Either<Failure, Device>> linkFlowToDevice(
    String deviceId,
    String flowId,
  ) async {
    try {
      final device = await remoteDataSource.linkFlowToDevice(deviceId, flowId);
      return Right(device);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, String>> unlinkFlowFromDevice(String deviceId) async {
    try {
      final message = await remoteDataSource.unlinkFlowFromDevice(deviceId);
      return Right(message);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, String>> deleteDevice(String deviceId) async {
    try {
      final message = await remoteDataSource.deleteDevice(deviceId);
      return Right(message);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> resetDeviceWifi(String resetWifiTopic) async {
    try {
      await remoteDataSource.resetDeviceWifi(resetWifiTopic);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }
}
