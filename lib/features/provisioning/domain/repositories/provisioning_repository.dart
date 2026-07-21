import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';

abstract interface class ProvisioningRepository {
  Future<Either<Failure, String?>> getCurrentWifiSSID();
  Future<Either<Failure, DeviceRegistrationCode>> getDeviceRegistrationCode();

  Future<Either<Failure, ManualDeviceRegistration>> registerDeviceManually({
    required String macAddress,
    required String mqttPass,
    String? name,
  });

  Future<Either<Failure, void>> provisionDevice({
    required String ssid,
    required String password,
    required String code,
    required String espName,
    required String backendUrl,
    required String mqttServer,
    required int mqttPort,
    required bool mqttUseTls,
  });
}
