import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';

class UnlinkFlowFromDevice implements UseCase<String, UnlinkFlowParams> {
  final DeviceRepository repository;

  UnlinkFlowFromDevice(this.repository);

  @override
  Future<Either<Failure, String>> call(UnlinkFlowParams params) {
    return repository.unlinkFlowFromDevice(params.deviceId);
  }
}

class UnlinkFlowParams extends Equatable {
  final String deviceId;

  const UnlinkFlowParams({required this.deviceId});

  @override
  List<Object?> get props => [deviceId];
}
