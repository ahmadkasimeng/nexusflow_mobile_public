part of 'mqtt_connection_bloc.dart';

sealed class MqttConnectionEvent {}

/// Triggered when the user logs in successfully.
/// Carries the MQTT credentials extracted from the [User] entity.
final class MqttConnect extends MqttConnectionEvent {
  final MqttCredentials credentials;
  MqttConnect({required this.credentials});
}

/// Triggered when the user logs out.
final class MqttDisconnectRequested extends MqttConnectionEvent {}

final class MqttRetryRequested extends MqttConnectionEvent {}

// Internal event fired by the service lifecycle stream.
final class _MqttTransportStateChanged extends MqttConnectionEvent {
  final MqttLifecycleEvent event;
  _MqttTransportStateChanged(this.event);
}

// Internal event fired when reconnect pause reasons change.
final class _MqttPauseReasonsChanged extends MqttConnectionEvent {
  final Set<MqttPauseReason> reasons;
  _MqttPauseReasonsChanged(this.reasons);
}

final class _MqttHealthChanged extends MqttConnectionEvent {
  final MqttConnectionHealth health;
  _MqttHealthChanged(this.health);
}

// Internal event used to serialize app-managed reconnect attempts.
final class _MqttReconnectRequested extends MqttConnectionEvent {}
