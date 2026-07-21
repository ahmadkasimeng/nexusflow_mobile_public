import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';

class RegisterDeviceManually
    implements UseCase<ManualDeviceRegistration, RegisterDeviceManuallyParams> {
  RegisterDeviceManually(this.repository);

  final ProvisioningRepository repository;

  @override
  Future<Either<Failure, ManualDeviceRegistration>> call(
    RegisterDeviceManuallyParams params,
  ) {
    return repository.registerDeviceManually(
      macAddress: params.macAddress,
      mqttPass: params.mqttPass,
      name: params.name,
    );
  }
}

class RegisterDeviceManuallyParams extends Equatable {
  const RegisterDeviceManuallyParams({
    required this.macAddress,
    required this.mqttPass,
    this.name,
  });

  final String macAddress;
  final String mqttPass;
  final String? name;

  @override
  List<Object?> get props => [macAddress, mqttPass, name];

  @override
  String toString() => 'RegisterDeviceManuallyParams([REDACTED])';
}
