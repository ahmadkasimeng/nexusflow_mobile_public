import 'package:equatable/equatable.dart';

/// Value object encapsulating MQTT broker credentials.
///
/// Used by [MqttConnectionBloc] to pass credentials without
/// depending on the full [User] entity.
class MqttCredentials extends Equatable {
  final String username;
  final String password;
  final String? clientId;

  const MqttCredentials({
    required this.username,
    required this.password,
    this.clientId,
  });

  @override
  List<Object?> get props => [username, password, clientId];

  @override
  String toString() {
    return 'MqttCredentials('
        'isConfigured: ${username.isNotEmpty && password.isNotEmpty}, '
        'hasClientId: ${clientId != null && clientId!.isNotEmpty}'
        ')';
  }
}
