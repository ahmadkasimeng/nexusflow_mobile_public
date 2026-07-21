import 'package:nexusflow_mobile/core/domain/entities/user.dart';

class UserModel extends User {
  const UserModel({
    required super.id,
    required super.email,
    required super.name,
    required super.isEmailVerified,
    super.mqttUsername,
    super.mqttPassword,
    super.mqttClientId,
    super.roles,
  });

  /// Parses the profile response.
  /// Supports both legacy (`_id`) and current (`id`) profile payloads.
  factory UserModel.fromJson(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] ?? map['_id'] ?? '',
      email: map['email'] ?? '',
      name: map['username'] ?? '',
      isEmailVerified: map['isEmailVerified'] == true,
      mqttUsername: map['username'],
      mqttPassword: map['mqtt_password'],
      roles: _parseRoles(map['roles']),
    );
  }

  factory UserModel.fromUser(User user) {
    return UserModel(
      id: user.id,
      email: user.email,
      name: user.name,
      isEmailVerified: user.isEmailVerified,
      mqttUsername: user.mqttUsername,
      mqttPassword: user.mqttPassword,
      mqttClientId: user.mqttClientId,
      roles: user.roles,
    );
  }

  /// Creates a copy with MQTT credentials from the login response merged in.
  /// Login response has `{ "mqtt": { "username": "...", "password": "...", "clientId": "..." } }`
  UserModel copyWithMqtt({
    String? mqttUsername,
    String? mqttPassword,
    String? mqttClientId,
  }) {
    return UserModel(
      id: id,
      email: email,
      name: name,
      isEmailVerified: isEmailVerified,
      mqttUsername: mqttUsername ?? this.mqttUsername,
      mqttPassword: mqttPassword ?? this.mqttPassword,
      mqttClientId: mqttClientId ?? this.mqttClientId,
      roles: roles,
    );
  }

  static List<String> _parseRoles(Object? value) {
    if (value is! List) return const [];
    return value
        .map((role) => role.toString().trim().toLowerCase())
        .where((role) => role.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }
}
