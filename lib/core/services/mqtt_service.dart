import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

/// Result of an MQTT connection attempt.
enum MqttConnectResult {
  /// Connected successfully.
  success,

  /// Broker rejected credentials (bad username or password).
  /// The caller should refresh credentials and retry.
  badCredentials,

  /// Connection policy currently blocks attempts (e.g. paused reconnect).
  paused,

  /// Connection failed for a reason other than credentials.
  failed,
}

/// Lifecycle events emitted by [MqttService].
enum MqttLifecycleEvent { connected, disconnected }

/// Singleton MQTT service wrapping `mqtt_client`.
///
/// Manages connection, subscriptions, publishing, and exposes
/// a broadcast stream of all incoming messages.
///
/// Credentials must be set via [updateCredentials] before calling [connect].
class MqttService {
  MqttServerClient? _client;
  String _host;
  int _port;
  String? _username;
  String? _password;
  String? _clientId;
  bool _isSecureConnection;
  Future<MqttConnectResult>? _connectInFlight;
  int _connectAttemptEpoch = 0;
  int _connectionGeneration = 0;
  bool _isDisposed = false;

  final StreamController<MqttReceivedMessage<MqttMessage>> _messageController =
      StreamController<MqttReceivedMessage<MqttMessage>>.broadcast();
  final StreamController<MqttLifecycleEvent> _lifecycleController =
      StreamController<MqttLifecycleEvent>.broadcast();

  /// Stream of all incoming MQTT messages for subscribed topics.
  Stream<MqttReceivedMessage<MqttMessage>> get messageStream =>
      _messageController.stream;
  Stream<MqttLifecycleEvent> get lifecycleStream => _lifecycleController.stream;

  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;
  int get connectionGeneration => _connectionGeneration;

  MqttService({
    required String host,
    int port = 8883,
    bool isSecureConnection = true,
  }) : _host = host,
       _isSecureConnection = isSecureConnection,
       _port = port {
    _validateBrokerConfiguration(
      host: host,
      port: port,
      isSecureConnection: isSecureConnection,
    );
  }

  void updateBroker({
    required String host,
    int port = 8883,
    bool isSecureConnection = true,
  }) {
    _validateBrokerConfiguration(
      host: host,
      port: port,
      isSecureConnection: isSecureConnection,
    );
    if (_host == host &&
        _port == port &&
        _isSecureConnection == isSecureConnection) {
      return;
    }

    AppLogger.i('MQTT: Broker transport configuration updated');
    _host = host;
    _port = port;
    _isSecureConnection = isSecureConnection;
    cancelPendingConnect();
    if (isConnected) {
      disconnect();
    }
  }

  /// Updates the MQTT credentials dynamically.
  /// Must be called before [connect].
  ///
  /// [clientId] from the server is appended with "_mobile" to distinguish
  /// mobile sessions from web sessions.
  void updateCredentials({
    required String username,
    required String password,
    String? clientId,
  }) {
    _username = username;
    _password = password;
    // I am going to make the clientid same as username.
    _clientId = clientId != null ? '${clientId}_mobile' : '${_username}_mobile';
    AppLogger.d('MQTT: Credentials updated');
  }

  /// Connects to the MQTT broker with TLS.
  ///
  /// Performs a single connection attempt.
  /// Returns [MqttConnectResult.badCredentials] only when the broker
  /// explicitly rejects the username/password.
  Future<MqttConnectResult> connect() async {
    if (isConnected) return MqttConnectResult.success;

    if (_connectInFlight != null) {
      AppLogger.d('MQTT: Reusing in-flight connect attempt');
      return _connectInFlight!;
    }

    final attemptEpoch = _connectAttemptEpoch;
    _connectInFlight = _attemptConnect(attemptEpoch);
    try {
      return await _connectInFlight!;
    } finally {
      _connectInFlight = null;
    }
  }

  /// Single connection attempt (extracted for retry logic).
  Future<MqttConnectResult> _attemptConnect(int attemptEpoch) async {
    if (_username == null || _password == null) {
      AppLogger.e('MQTT: Cannot connect - credentials not set');
      return MqttConnectResult.failed;
    }

    AppLogger.i('MQTT: Connection attempt');

    // Clean up any previous failed client
    _cleanupClient(silent: true);

    final effectiveClientId =
        _clientId ??
        'nexusflow_mobile_${DateTime.now().millisecondsSinceEpoch}';
    _client = MqttServerClient.withPort(_host, effectiveClientId, _port);

    _client!.secure = _isSecureConnection;
    _client!
      ..logging(on: false)
      ..connectTimeoutPeriod =
          30000 // 30 seconds for TLS handshake
      ..keepAlivePeriod = 120
      // Reconnect orchestration is app-managed (manager + auth refresh),
      // not SDK auto-reconnect driven.
      ..onDisconnected = _onDisconnected
      ..onConnected = _onConnected;

    final connMessage = MqttConnectMessage()
        .withClientIdentifier(effectiveClientId)
        .authenticateAs(_username!, _password!)
        .startClean();

    _client!.connectionMessage = connMessage;

    try {
      AppLogger.i('MQTT: Connecting to configured broker');
      await _client!.connect();
    } on NoConnectionException {
      AppLogger.e('MQTT: Broker connection was rejected');
      final returnCode = _client?.connectionStatus?.returnCode;
      _cleanupClient(silent: true);
      if (returnCode == MqttConnectReturnCode.badUsernameOrPassword) {
        AppLogger.w(
          'MQTT: Broker rejected credentials (bad username/password)',
        );
        return MqttConnectResult.badCredentials;
      }
      return MqttConnectResult.failed;
    } on SocketException {
      AppLogger.e('MQTT: Socket connection failed');
      _cleanupClient(silent: true);
      return MqttConnectResult.failed;
    } catch (e) {
      AppLogger.e('MQTT: Connection failed (${e.runtimeType})');
      _cleanupClient(silent: true);
      return MqttConnectResult.failed;
    }

    if (attemptEpoch != _connectAttemptEpoch) {
      AppLogger.w('MQTT: Ignoring stale connect result after cancel request');
      _cleanupClient(silent: true);
      return MqttConnectResult.failed;
    }

    if (!isConnected) {
      // Check return code for bad credentials
      final returnCode = _client?.connectionStatus?.returnCode;
      AppLogger.e('MQTT: Connection failed');
      _cleanupClient(silent: true);
      if (returnCode == MqttConnectReturnCode.badUsernameOrPassword) {
        return MqttConnectResult.badCredentials;
      }
      return MqttConnectResult.failed;
    }

    // Forward all incoming messages to the broadcast stream.
    _client!.updates?.listen((List<MqttReceivedMessage<MqttMessage>> messages) {
      for (final msg in messages) {
        _messageController.add(msg);
      }
    });

    _connectionGeneration++;
    AppLogger.i('MQTT: Connected successfully');
    return MqttConnectResult.success;
  }

  static void _validateBrokerConfiguration({
    required String host,
    required int port,
    required bool isSecureConnection,
  }) {
    if (host.trim().isEmpty ||
        host.contains('://') ||
        host.contains('/') ||
        host.contains(RegExp(r'\s'))) {
      throw ArgumentError.value(host, 'host', 'must be a hostname or IP');
    }
    if (port < 1 || port > 65535) {
      throw RangeError.range(port, 1, 65535, 'port');
    }
    AppEnvironment.validateMqttTransport(
      host: host,
      useTls: isSecureConnection,
    );
  }

  /// Subscribes to a topic with QoS 1.
  void subscribe(String topic) {
    if (!isConnected) {
      AppLogger.w('MQTT: Cannot subscribe, not connected');
      return;
    }
    AppLogger.d('MQTT: Subscribing');
    _client!.subscribe(topic, MqttQos.atLeastOnce);
  }

  /// Unsubscribes from a topic.
  void unsubscribe(String topic) {
    if (!isConnected) return;
    AppLogger.d('MQTT: Unsubscribing');
    _client!.unsubscribe(topic);
  }

  /// Publishes a JSON payload to a topic.
  void publish(String topic, Map<String, dynamic> payload) {
    if (!isConnected) {
      AppLogger.w('MQTT: Cannot publish, not connected');
      return;
    }
    final builder = MqttClientPayloadBuilder();
    builder.addString(jsonEncode(payload));
    AppLogger.d('MQTT: Publishing JSON message');
    _client!.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
  }

  /// Publishes a raw string payload (including empty) to a topic.
  void publishRaw(String topic, String payload) {
    if (!isConnected) {
      AppLogger.w('MQTT: Cannot publish, not connected');
      return;
    }
    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);
    AppLogger.d('MQTT: Publishing raw message');
    _client!.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
  }

  /// Disconnects from the broker and cleans up.
  void disconnect() {
    AppLogger.i('MQTT: Disconnecting...');
    _connectAttemptEpoch++;
    _cleanupClient(silent: false);
  }

  /// Ends the account-scoped MQTT context and removes credentials from memory.
  ///
  /// Ordinary transport disconnects intentionally retain credentials for
  /// reconnect. Logout, broker changes, and disposal must call this method.
  void clearCredentials() {
    disconnect();
    _username = null;
    _password = null;
    _clientId = null;
    AppLogger.i('MQTT: Account credentials cleared');
  }

  /// Cancels any pending connect attempt and clears stale connection context.
  void cancelPendingConnect() {
    _connectAttemptEpoch++;
    if (_connectInFlight != null) {
      AppLogger.i('MQTT: Cancelling in-flight connect attempt');
    }
    _connectInFlight = null;
    // Do not tear down an already healthy connection.
    if (!isConnected) {
      _cleanupClient(silent: true);
    }
  }

  /// Disposes the service entirely.
  void dispose() {
    _isDisposed = true;
    clearCredentials();
    _messageController.close();
    _lifecycleController.close();
  }

  // --- Callbacks ---

  void _onConnected() {
    AppLogger.i('MQTT: onConnected callback');
    _emitLifecycleEvent(MqttLifecycleEvent.connected);
  }

  void _onDisconnected() {
    AppLogger.w('MQTT: onDisconnected callback');
    _emitLifecycleEvent(MqttLifecycleEvent.disconnected);
  }

  void _cleanupClient({required bool silent}) {
    final client = _client;
    if (client == null) return;

    if (silent) {
      client.onDisconnected = null;
      client.onConnected = null;
    }

    client.disconnect();
    _client = null;
  }

  void _emitLifecycleEvent(MqttLifecycleEvent event) {
    if (_isDisposed || _lifecycleController.isClosed) return;
    _lifecycleController.add(event);
  }
}
