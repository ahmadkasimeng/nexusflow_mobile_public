import 'package:mqtt_client/mqtt_client.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

/// Feature-facing MQTT abstraction.
///
/// Data sources should depend on this contract instead of [MqttService].
abstract interface class MqttGateway {
  bool get isConnected;

  Future<void> ensureConnected();

  Stream<String> subscribeText(String topic);

  Future<void> publishJson(String topic, Map<String, dynamic> payload);

  Future<void> publishRaw(String topic, String payload);

  /// Invalidates all account-scoped subscriptions and pending operations.
  void invalidateSession();
}

class MqttGatewayImpl implements MqttGateway {
  final MqttService _mqttService;
  final MqttConnectionManager _connectionManager;
  final Map<String, int> _topicRefCounts = {};
  int _lastSyncedConnectionGeneration = -1;
  int _sessionEpoch = 0;

  MqttGatewayImpl({
    required MqttService mqttService,
    required MqttConnectionManager connectionManager,
  }) : _mqttService = mqttService,
       _connectionManager = connectionManager {
    _connectionManager.lifecycleStream.listen((event) {
      if (event == MqttLifecycleEvent.connected) {
        AppLogger.d('MQTT Gateway: lifecycle connected -> sync subscriptions');
        _resubscribeTopicsAfterReconnectIfNeeded();
      }
      if (event == MqttLifecycleEvent.disconnected) {
        AppLogger.d(
          'MQTT Gateway: lifecycle disconnected '
          '(trackedTopics=${_topicRefCounts.length})',
        );
      }
    });
    _connectionManager.sessionInvalidationStream.listen((_) {
      invalidateSession();
    });
  }

  @override
  bool get isConnected => _mqttService.isConnected;

  @override
  Future<void> ensureConnected() async {
    final result = await _connectionManager.ensureConnected();
    if (result == MqttConnectResult.paused) {
      throw ServerException(
        'MQTT reconnect is paused: ${_connectionManager.pauseReasons.map((r) => r.label).join(', ')}',
      );
    }
    if (result != MqttConnectResult.success) {
      throw ServerException('Failed to connect to MQTT broker: $result');
    }

    _resubscribeTopicsAfterReconnectIfNeeded();
  }

  @override
  Stream<String> subscribeText(String topic) async* {
    final sessionEpoch = _sessionEpoch;
    await ensureConnected();
    if (sessionEpoch != _sessionEpoch) return;
    _acquireTopic(topic, sessionEpoch);

    try {
      await for (final mqttMessage in _mqttService.messageStream) {
        if (sessionEpoch != _sessionEpoch) return;
        if (mqttMessage.topic != topic) continue;
        try {
          final message = mqttMessage.payload as MqttPublishMessage;
          final payload = MqttPublishPayload.bytesToStringAsString(
            message.payload.message,
          ).trim();
          yield payload;
        } catch (_) {
          AppLogger.e('MQTT Gateway: Failed to parse incoming payload');
        }
      }
    } finally {
      _releaseTopic(topic, sessionEpoch);
    }
  }

  @override
  Future<void> publishJson(String topic, Map<String, dynamic> payload) async {
    final sessionEpoch = _sessionEpoch;
    await ensureConnected();
    _throwIfSessionChanged(sessionEpoch);
    _mqttService.publish(topic, payload);
  }

  @override
  Future<void> publishRaw(String topic, String payload) async {
    final sessionEpoch = _sessionEpoch;
    await ensureConnected();
    _throwIfSessionChanged(sessionEpoch);
    _mqttService.publishRaw(topic, payload);
  }

  @override
  void invalidateSession() {
    _sessionEpoch++;
    _topicRefCounts.clear();
    _lastSyncedConnectionGeneration = -1;
    AppLogger.i('MQTT Gateway: Cleared account-scoped subscriptions');
  }

  void _acquireTopic(String topic, int sessionEpoch) {
    if (sessionEpoch != _sessionEpoch) return;
    final currentCount = _topicRefCounts[topic] ?? 0;
    if (currentCount == 0) {
      _mqttService.subscribe(topic);
      AppLogger.d('MQTT Gateway: first listener subscribed');
    }
    _topicRefCounts[topic] = currentCount + 1;
    AppLogger.d(
      'MQTT Gateway: acquire subscription count=${_topicRefCounts[topic]} '
      'totalTracked=${_topicRefCounts.length}',
    );
  }

  void _releaseTopic(String topic, int sessionEpoch) {
    if (sessionEpoch != _sessionEpoch) return;
    final currentCount = _topicRefCounts[topic];
    if (currentCount == null) return;

    if (currentCount <= 1) {
      _topicRefCounts.remove(topic);
      // Do NOT send an UNSUBSCRIBE packet to the broker here.
      // The mqtt_client library (or broker) tears down the TCP connection
      // when it receives an UNSUBSCRIBE packet, even if other subscriptions
      // remain active. Instead, we only clean up the Dart-side ref-count.
      // Messages for this topic may still arrive from the broker but will
      // be discarded (no active async* generator is listening).
      // The broker-level subscription is cleaned up on disconnect (logout).
      AppLogger.d(
        'MQTT Gateway: last listener closed '
        '(broker subscription kept alive)',
      );
      AppLogger.d(
        'MQTT Gateway: release subscription count=0 '
        'totalTracked=${_topicRefCounts.length}',
      );
      return;
    }

    _topicRefCounts[topic] = currentCount - 1;
    AppLogger.d(
      'MQTT Gateway: listener closed, remaining=${_topicRefCounts[topic]}',
    );
    AppLogger.d(
      'MQTT Gateway: release subscription count=${_topicRefCounts[topic]} '
      'totalTracked=${_topicRefCounts.length}',
    );
  }

  void _resubscribeTopicsAfterReconnectIfNeeded() {
    if (!_mqttService.isConnected) return;

    final currentGeneration = _mqttService.connectionGeneration;
    if (currentGeneration == _lastSyncedConnectionGeneration) return;

    _lastSyncedConnectionGeneration = currentGeneration;
    if (_topicRefCounts.isEmpty) return;

    for (final topic in _topicRefCounts.keys) {
      _mqttService.subscribe(topic);
      AppLogger.d('MQTT Gateway: re-subscribed after reconnect');
    }
  }

  void _throwIfSessionChanged(int sessionEpoch) {
    if (sessionEpoch != _sessionEpoch) {
      throw ServerException('MQTT account session changed.');
    }
  }
}
