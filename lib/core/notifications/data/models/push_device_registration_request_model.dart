import 'package:nexusflow_mobile/core/notifications/domain/entities/push_device_registration.dart';

class PushDeviceRegistrationRequestModel extends PushDeviceRegistration {
  const PushDeviceRegistrationRequestModel({
    required super.deviceId,
    required super.platform,
    required super.fcmToken,
    required super.appVersion,
    required super.locale,
  });

  factory PushDeviceRegistrationRequestModel.fromEntity(
    PushDeviceRegistration registration,
  ) {
    return PushDeviceRegistrationRequestModel(
      deviceId: registration.deviceId,
      platform: registration.platform,
      fcmToken: registration.fcmToken,
      appVersion: registration.appVersion,
      locale: registration.locale,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceId': deviceId,
      'platform': platform,
      'fcmToken': fcmToken,
      'appVersion': appVersion,
      'locale': locale,
    };
  }
}
