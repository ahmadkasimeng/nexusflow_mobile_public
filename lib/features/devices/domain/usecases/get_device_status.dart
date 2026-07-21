import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import '../repositories/device_repository.dart';

class GetDeviceStatus implements UseCase<DeviceStatus, DeviceStatusParams> {
  final DeviceRepository repository;

  GetDeviceStatus(this.repository);

  @override
  Future<Either<Failure, DeviceStatus>> call(DeviceStatusParams params) async {
    return await repository.getDeviceStatus(params.deviceId);
  }
}

class DeviceStatusParams extends Equatable {
  final String deviceId;

  const DeviceStatusParams({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}
