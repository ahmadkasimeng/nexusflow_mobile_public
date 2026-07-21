import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';

class DeleteDevice implements UseCase<String, DeleteDeviceParams> {
  final DeviceRepository repository;

  DeleteDevice(this.repository);

  @override
  Future<Either<Failure, String>> call(DeleteDeviceParams params) async {
    return repository.deleteDevice(params.deviceId);
  }
}

class DeleteDeviceParams extends Equatable {
  final String deviceId;

  const DeleteDeviceParams({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}
