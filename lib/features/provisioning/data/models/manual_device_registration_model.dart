import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';

class ManualDeviceRegistrationModel extends ManualDeviceRegistration {
  const ManualDeviceRegistrationModel({
    required super.id,
    required super.macAddress,
    required super.name,
    required super.status,
    required super.accessToken,
    required super.tokenDeviceId,
    super.ownerId,
    super.createdAt,
    super.updatedAt,
  });

  factory ManualDeviceRegistrationModel.fromJson(Map<String, dynamic> json) {
    final token = json['token'];
    final tokenMap = token is Map<String, dynamic> ? token : null;
    final id =
        json['_id']?.toString() ??
        json['id']?.toString() ??
        tokenMap?['deviceId']?.toString() ??
        '';
    final accessToken = tokenMap?['accessToken']?.toString() ?? '';

    if (id.isEmpty || accessToken.isEmpty) {
      throw const FormatException('Invalid manual registration response');
    }

    return ManualDeviceRegistrationModel(
      id: id,
      macAddress: json['macAddress']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      ownerId: json['ownerId']?.toString(),
      accessToken: accessToken,
      tokenDeviceId: tokenMap?['deviceId']?.toString() ?? id,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }
}
