class PushDeviceRegistration {
  const PushDeviceRegistration({
    required this.deviceId,
    required this.platform,
    required this.fcmToken,
    required this.appVersion,
    required this.locale,
  });

  final String deviceId;
  final String platform;
  final String fcmToken;
  final String appVersion;
  final String locale;
}
