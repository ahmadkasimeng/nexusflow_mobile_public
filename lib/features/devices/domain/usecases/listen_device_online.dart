import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';

import '../repositories/device_repository.dart';

class SubscribeToDeviceStatus {
  final DeviceRepository repository;

  SubscribeToDeviceStatus(this.repository);

  Stream<Either<Failure, DeviceStatus>> call(SubscribeParams params) {
    return repository.subscribeToDeviceStatus(
      params.deviceId,
      params.statusTopic,
    );
  }
}

class SubscribeParams extends Equatable {
  final String deviceId;
  final String statusTopic;

  const SubscribeParams({required this.deviceId, required this.statusTopic});

  @override
  List<Object?> get props => [deviceId, statusTopic];
}
