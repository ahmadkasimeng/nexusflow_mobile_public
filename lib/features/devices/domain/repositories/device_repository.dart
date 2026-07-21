import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';

abstract class DeviceRepository {
  Future<Either<Failure, PaginatedResult<Device>>> getDevicesPage(
    PaginationQuery query,
  );

  Future<Either<Failure, DeviceStatus>> getDeviceStatus(String deviceId);

  Stream<Either<Failure, DeviceStatus>> subscribeToDeviceStatus(
    String deviceId,
    String statusTopic,
  );

  Stream<Either<Failure, DeviceMetrics>> subscribeToDeviceMetrics(
    String macAddress,
    String metricsTopic,
  );

  Future<void> unsubscribeAll();

  Future<Either<Failure, Device>> linkFlowToDevice(
    String deviceId,
    String flowId,
  );

  Future<Either<Failure, String>> unlinkFlowFromDevice(String deviceId);

  Future<Either<Failure, String>> deleteDevice(String deviceId);

  Future<Either<Failure, void>> resetDeviceWifi(String resetWifiTopic);
}
