part of 'manual_device_registration_cubit.dart';

sealed class ManualDeviceRegistrationState {
  const ManualDeviceRegistrationState();
}

final class ManualDeviceRegistrationInitial
    extends ManualDeviceRegistrationState {
  const ManualDeviceRegistrationInitial();
}

final class ManualDeviceRegistrationLoading
    extends ManualDeviceRegistrationState {
  const ManualDeviceRegistrationLoading();
}

final class ManualDeviceRegistrationSuccess
    extends ManualDeviceRegistrationState {
  const ManualDeviceRegistrationSuccess({
    required this.registration,
    required this.mqttPass,
  });

  final ManualDeviceRegistration registration;
  final String mqttPass;
}

final class ManualDeviceRegistrationFailure
    extends ManualDeviceRegistrationState {
  const ManualDeviceRegistrationFailure(this.error);

  final String error;
}
