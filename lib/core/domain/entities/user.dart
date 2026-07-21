import 'package:equatable/equatable.dart';

class User extends Equatable {
  final String id;
  final String email;
  final String name;
  final bool isEmailVerified;
  final String? mqttUsername;
  final String? mqttPassword;
  final String? mqttClientId;
  final List<String> roles;

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.isEmailVerified,
    this.mqttUsername,
    this.mqttPassword,
    this.mqttClientId,
    this.roles = const [],
  });

  bool get hasAdminAccess {
    final normalized = roles.map((role) => role.toLowerCase()).toSet();
    return normalized.contains('admin') || normalized.contains('owner');
  }

  @override
  List<Object?> get props => [
    id,
    email,
    name,
    isEmailVerified,
    mqttUsername,
    mqttPassword,
    mqttClientId,
    roles,
  ];

  @override
  String toString() {
    return 'User('
        'isEmailVerified: $isEmailVerified, '
        'roleCount: ${roles.length}, '
        'hasMqttCredentials: ${mqttUsername != null && mqttPassword != null}, '
        'hasMqttClientId: ${mqttClientId != null}'
        ')';
  }
}
