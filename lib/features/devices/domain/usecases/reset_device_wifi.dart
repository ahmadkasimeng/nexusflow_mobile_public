import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';

class ResetDeviceWifi implements UseCase<void, ResetDeviceWifiParams> {
  final DeviceRepository repository;

  ResetDeviceWifi(this.repository);

  @override
  Future<Either<Failure, void>> call(ResetDeviceWifiParams params) async {
    return repository.resetDeviceWifi(params.resetWifiTopic);
  }
}

class ResetDeviceWifiParams extends Equatable {
  final String resetWifiTopic;

  const ResetDeviceWifiParams({required this.resetWifiTopic});

  @override
  List<Object?> get props => [resetWifiTopic];
}
