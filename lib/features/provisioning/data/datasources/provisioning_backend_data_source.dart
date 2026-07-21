import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';

/// Authenticated backend operations used during device provisioning.
abstract interface class ProvisioningBackendDataSource {
  Future<DeviceRegistrationCode> getDeviceRegistrationCode();

  Future<ManualDeviceRegistration> registerDeviceManually({
    required String macAddress,
    required String mqttPass,
    String? name,
  });
}
