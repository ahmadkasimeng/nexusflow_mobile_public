import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';

class ProvisionDevice implements UseCase<void, ProvisionDeviceParams> {
  final ProvisioningRepository repository;

  ProvisionDevice(this.repository);

  @override
  Future<Either<Failure, void>> call(ProvisionDeviceParams params) async {
    return await repository.provisionDevice(
      ssid: params.ssid,
      password: params.password,
      code: params.code,
      espName: params.espName,
      backendUrl: params.backendUrl,
      mqttServer: params.mqttServer,
      mqttPort: params.mqttPort,
      mqttUseTls: params.mqttUseTls,
    );
  }
}

class ProvisionDeviceParams extends Equatable {
  final String ssid;
  final String password;
  final String code;
  final String espName;
  final String backendUrl;
  final String mqttServer;
  final int mqttPort;
  final bool mqttUseTls;

  const ProvisionDeviceParams({
    required this.ssid,
    required this.password,
    required this.code,
    required this.espName,
    required this.backendUrl,
    required this.mqttServer,
    required this.mqttPort,
    required this.mqttUseTls,
  });

  @override
  List<Object?> get props => [
    ssid,
    password,
    code,
    espName,
    backendUrl,
    mqttServer,
    mqttPort,
    mqttUseTls,
  ];

  @override
  String toString() => 'ProvisionDeviceParams([REDACTED])';
}
