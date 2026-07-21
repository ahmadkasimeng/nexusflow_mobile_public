import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';

class MetricsParams {
  final String macAddress;
  final String metricsTopic;

  const MetricsParams({required this.macAddress, required this.metricsTopic});
}

class SubscribeToDeviceMetrics {
  final DeviceRepository repository;
  SubscribeToDeviceMetrics(this.repository);

  Stream<Either<Failure, DeviceMetrics>> call(MetricsParams params) {
    return repository.subscribeToDeviceMetrics(
      params.macAddress,
      params.metricsTopic,
    );
  }
}
