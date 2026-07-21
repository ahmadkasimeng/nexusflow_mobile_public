import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';

class LinkFlowToDevice implements UseCase<Device, LinkFlowParams> {
  final DeviceRepository repository;

  LinkFlowToDevice(this.repository);

  @override
  Future<Either<Failure, Device>> call(LinkFlowParams params) {
    return repository.linkFlowToDevice(params.deviceId, params.flowId);
  }
}

class LinkFlowParams {
  final String deviceId;
  final String flowId;

  const LinkFlowParams({required this.deviceId, required this.flowId});
}
