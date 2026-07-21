class ManualDeviceRegistration {
  const ManualDeviceRegistration({
    required this.id,
    required this.macAddress,
    required this.name,
    required this.status,
    required this.accessToken,
    required this.tokenDeviceId,
    this.ownerId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String macAddress;
  final String name;
  final String status;
  final String accessToken;
  final String tokenDeviceId;
  final String? ownerId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}
