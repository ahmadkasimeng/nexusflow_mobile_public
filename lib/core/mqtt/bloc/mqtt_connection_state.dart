part of 'mqtt_connection_bloc.dart';

sealed class MqttConnectionState {
  const MqttConnectionState();
}

/// No MQTT connection has been attempted.
final class MqttDisconnected extends MqttConnectionState {
  const MqttDisconnected();
}

/// A connection attempt is in progress.
final class MqttConnecting extends MqttConnectionState {
  const MqttConnecting();
}

/// Successfully connected to the MQTT broker.
final class MqttConnected extends MqttConnectionState {
  const MqttConnected();
}

final class MqttRetrying extends MqttConnectionState {
  final int attempt;
  final DateTime? nextRetryAt;

  const MqttRetrying({required this.attempt, this.nextRetryAt});
}

/// Connection attempts are intentionally paused by policy reasons.
final class MqttPaused extends MqttConnectionState {
  final Set<MqttPauseReason> reasons;

  MqttPaused(Set<MqttPauseReason> reasons)
    : reasons = Set<MqttPauseReason>.unmodifiable(reasons);
}

/// MQTT credentials were rejected; refreshing from the server.
final class MqttRefreshingCredentials extends MqttConnectionState {
  const MqttRefreshingCredentials();
}

/// Connection failed or credential refresh failed.
final class MqttConnectionError extends MqttConnectionState {
  final String message;
  final bool isPermanent;

  const MqttConnectionError(this.message, {this.isPermanent = false});
}
