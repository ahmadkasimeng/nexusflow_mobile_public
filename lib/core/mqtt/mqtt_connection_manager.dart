import 'dart:async';

import 'package:nexusflow_mobile/core/domain/usecases/current_user.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

enum MqttPauseReason { manual, noInternet, provisioning, appNotForeground }

enum MqttHealthStatus {
  disconnected,
  connecting,
  connected,
  paused,
  retrying,
  failed,
}

class MqttConnectionHealth {
  final MqttHealthStatus status;
  final Set<MqttPauseReason> pauseReasons;
  final int reconnectAttempt;
  final DateTime? nextRetryAt;
  final String? message;
  final int connectionContextGeneration;

  MqttConnectionHealth({
    required this.status,
    Set<MqttPauseReason> pauseReasons = const {},
    this.reconnectAttempt = 0,
    this.nextRetryAt,
    this.message,
    this.connectionContextGeneration = 0,
  }) : pauseReasons = Set<MqttPauseReason>.unmodifiable(pauseReasons);

  bool get canRetryNow =>
      status == MqttHealthStatus.disconnected ||
      status == MqttHealthStatus.retrying ||
      status == MqttHealthStatus.failed;
}

extension MqttPauseReasonLabel on MqttPauseReason {
  String get label {
    switch (this) {
      case MqttPauseReason.manual:
        return 'manual';
      case MqttPauseReason.noInternet:
        return 'no_internet';
      case MqttPauseReason.provisioning:
        return 'provisioning';
      case MqttPauseReason.appNotForeground:
        return 'app_not_foreground';
    }
  }
}

/// Orchestrates MQTT connection lifecycle and credential refresh.
///
/// This sits above [MqttService] and below presentation layer BLoCs.
class MqttConnectionManager {
  final MqttService _mqttService;
  final CurrentUserUseCase _currentUserUseCase;

  MqttCredentials? _credentials;
  ({int generation, Future<MqttConnectResult> future})? _connectInFlight;
  StreamSubscription<MqttLifecycleEvent>? _lifecycleSub;

  final Set<MqttPauseReason> _pauseReasons = <MqttPauseReason>{};
  final StreamController<Set<MqttPauseReason>> _pauseReasonsController =
      StreamController<Set<MqttPauseReason>>.broadcast();
  final StreamController<void> _reconnectSignalController =
      StreamController<void>.broadcast();
  final StreamController<MqttConnectionHealth> _healthController =
      StreamController<MqttConnectionHealth>.broadcast();
  final StreamController<void> _sessionInvalidationController =
      StreamController<void>.broadcast(sync: true);

  bool _desiredConnection = false;
  bool _hasActiveSessionContext = false;
  bool _reconnectLoopRunning = false;
  int _reconnectAttempt = 0;
  int _connectionContextGeneration = 0;
  bool _isDisposed = false;
  MqttConnectionHealth _health = MqttConnectionHealth(
    status: MqttHealthStatus.disconnected,
  );

  MqttConnectionManager({
    required MqttService mqttService,
    required CurrentUserUseCase currentUserUseCase,
  }) : _mqttService = mqttService,
       _currentUserUseCase = currentUserUseCase {
    _lifecycleSub = _mqttService.lifecycleStream.listen(_onLifecycleEvent);
  }

  bool get isConnected => _mqttService.isConnected;
  Stream<MqttLifecycleEvent> get lifecycleStream =>
      _mqttService.lifecycleStream;
  bool get shouldMaintainConnection => _desiredConnection;
  bool get isReconnectPaused => _pauseReasons.isNotEmpty;
  Set<MqttPauseReason> get pauseReasons => Set.unmodifiable(_pauseReasons);
  Stream<Set<MqttPauseReason>> get pauseReasonsStream =>
      _pauseReasonsController.stream;
  MqttConnectionHealth get health => _health;
  Stream<MqttConnectionHealth> get healthStream => _healthController.stream;
  int get connectionContextGeneration => _connectionContextGeneration;
  Stream<void> get sessionInvalidationStream =>
      _sessionInvalidationController.stream;

  void updateBroker({
    required String host,
    int port = 8883,
    bool isSecureConnection = true,
  }) {
    _invalidateAccountSession();
    _mqttService.updateBroker(
      host: host,
      port: port,
      isSecureConnection: isSecureConnection,
    );
  }

  void updateCredentials(MqttCredentials credentials) {
    _replaceSessionCredentials(credentials);
  }

  void _applyCredentials(MqttCredentials credentials) {
    _credentials = credentials;
    _mqttService.updateCredentials(
      username: credentials.username,
      password: credentials.password,
      clientId: credentials.clientId,
    );
  }

  Future<MqttConnectResult> connectWithCredentials(
    MqttCredentials credentials,
  ) async {
    final generation = _replaceSessionCredentials(credentials);
    _desiredConnection = true;
    _signalReconnectLoop();
    final result = await _ensureConnectedForGeneration(generation);
    if (_isConnectionWorkCurrent(generation) &&
        result != MqttConnectResult.success) {
      _ensureReconnectLoopRunning();
    }
    return _isConnectionWorkCurrent(generation)
        ? result
        : MqttConnectResult.failed;
  }

  Future<MqttConnectResult> ensureConnected() async {
    if (!_hasActiveSessionContext) {
      AppLogger.w('MQTT Manager: No active account connection context');
      return MqttConnectResult.failed;
    }

    _desiredConnection = true;
    return _ensureConnectedForGeneration(_connectionContextGeneration);
  }

  Future<MqttConnectResult> _ensureConnectedForGeneration(
    int generation,
  ) async {
    if (!_isConnectionWorkCurrent(generation)) {
      return MqttConnectResult.failed;
    }

    if (_mqttService.isConnected) return MqttConnectResult.success;
    if (isReconnectPaused) {
      AppLogger.i(
        'MQTT Manager: ensureConnected blocked (paused=${_pauseReasonsDebug()})',
      );
      return MqttConnectResult.paused;
    }

    _emitHealth(MqttHealthStatus.connecting);
    final result = await _runConnectAttempt(generation);
    if (_isConnectionWorkCurrent(generation) &&
        result != MqttConnectResult.success) {
      _ensureReconnectLoopRunning();
    }
    return _isConnectionWorkCurrent(generation)
        ? result
        : MqttConnectResult.failed;
  }

  Future<MqttConnectResult> _runConnectAttempt(int generation) async {
    while (_connectInFlight != null) {
      final existing = _connectInFlight!;
      if (existing.generation == generation) {
        AppLogger.d('MQTT Manager: Reusing in-flight ensureConnected');
        return existing.future;
      }

      // MqttService owns a single mutable client. Serialize account changes so
      // the cancelled attempt can finish cleanup before a new account starts.
      await existing.future;
      if (!_isConnectionWorkCurrent(generation)) {
        return MqttConnectResult.failed;
      }
    }

    if (!_isConnectionWorkCurrent(generation)) {
      return MqttConnectResult.failed;
    }

    final future = _connectInternal(generation);
    _connectInFlight = (generation: generation, future: future);
    try {
      return await future;
    } finally {
      if (identical(_connectInFlight?.future, future)) {
        _connectInFlight = null;
      }
    }
  }

  Future<MqttConnectResult> _connectInternal(int generation) async {
    if (!_isConnectionWorkCurrent(generation)) {
      return MqttConnectResult.failed;
    }

    if (isReconnectPaused) {
      return MqttConnectResult.paused;
    }

    if (_credentials == null) {
      final fetched = await _fetchFreshCredentials();
      if (!_isConnectionWorkCurrent(generation)) {
        return MqttConnectResult.failed;
      }
      if (fetched == null) return MqttConnectResult.failed;
      _applyCredentials(fetched);
    }

    var result = await _mqttService.connect();
    if (!_isConnectionWorkCurrent(generation)) {
      return MqttConnectResult.failed;
    }

    if (result == MqttConnectResult.badCredentials) {
      AppLogger.w('MQTT Manager: Bad credentials, refreshing...');
      final refreshed = await _fetchFreshCredentials();
      if (!_isConnectionWorkCurrent(generation)) {
        return MqttConnectResult.failed;
      }
      if (refreshed == null) return MqttConnectResult.failed;

      _applyCredentials(refreshed);
      result = await _mqttService.connect();
      if (!_isConnectionWorkCurrent(generation)) {
        return MqttConnectResult.failed;
      }
    }

    if (result == MqttConnectResult.success && isReconnectPaused) {
      AppLogger.w(
        'MQTT Manager: Connected while paused, disconnecting '
        '(paused=${_pauseReasonsDebug()})',
      );
      _mqttService.disconnect();
      return MqttConnectResult.paused;
    }

    if (result == MqttConnectResult.success) {
      _emitHealth(MqttHealthStatus.connected);
    } else if (result == MqttConnectResult.badCredentials) {
      _emitHealth(
        MqttHealthStatus.failed,
        message: 'MQTT credentials were rejected after refresh retry.',
      );
    }

    return result;
  }

  Future<MqttCredentials?> _fetchFreshCredentials() async {
    final userResult = await _currentUserUseCase.call(NoParams());

    return userResult.fold(
      (_) {
        AppLogger.e('MQTT Manager: Failed to refresh credentials');
        return null;
      },
      (user) {
        if (user.mqttUsername == null ||
            user.mqttPassword == null ||
            user.mqttUsername!.isEmpty ||
            user.mqttPassword!.isEmpty) {
          AppLogger.e('MQTT Manager: Incomplete MQTT credentials in profile');
          return null;
        }

        return MqttCredentials(
          username: user.mqttUsername!,
          password: user.mqttPassword!,
          clientId: user.mqttClientId,
        );
      },
    );
  }

  void pauseReconnection(MqttPauseReason reason, {bool disconnectNow = false}) {
    if (_pauseReasons.add(reason)) {
      AppLogger.i('MQTT Manager: Paused reconnect reason=${reason.label}');
      _mqttService.cancelPendingConnect();
      _emitPauseReasonsChanged();
      _emitHealth(MqttHealthStatus.paused);
      _signalReconnectLoop();
    }

    if (disconnectNow && _mqttService.isConnected) {
      AppLogger.i(
        'MQTT Manager: Disconnecting active session due to pause '
        'reason=${reason.label}',
      );
      _mqttService.disconnect();
    }
  }

  void resumeReconnection(MqttPauseReason reason, {bool resetBackoff = false}) {
    if (!_pauseReasons.remove(reason)) return;

    if (resetBackoff) {
      _reconnectAttempt = 0;
    }

    AppLogger.i(
      'MQTT Manager: Resumed reconnect reason=${reason.label} '
      '(remaining=${_pauseReasonsDebug()})',
    );
    _emitPauseReasonsChanged();
    _emitHealth(
      _mqttService.isConnected
          ? MqttHealthStatus.connected
          : MqttHealthStatus.disconnected,
    );
    _signalReconnectLoop();
    _ensureReconnectLoopRunning();
  }

  void setDesiredConnection(
    bool shouldMaintainConnection, {
    bool disconnectNow = false,
  }) {
    _desiredConnection = shouldMaintainConnection;
    if (!_desiredConnection) {
      _connectionContextGeneration++;
      _reconnectAttempt = 0;
      _signalReconnectLoop();
      _mqttService.cancelPendingConnect();
      if (disconnectNow) {
        _mqttService.disconnect();
      }
      _emitHealth(MqttHealthStatus.disconnected);
      return;
    }

    if (!_hasActiveSessionContext) return;
    _ensureReconnectLoopRunning();
  }

  void disconnect() {
    _invalidateAccountSession();
  }

  Future<MqttConnectResult> retryNow({bool resetBackoff = true}) async {
    if (!_hasActiveSessionContext) {
      return MqttConnectResult.failed;
    }

    if (resetBackoff) {
      _reconnectAttempt = 0;
    }
    _desiredConnection = true;
    _signalReconnectLoop();

    if (isReconnectPaused) {
      _emitHealth(MqttHealthStatus.paused);
      return MqttConnectResult.paused;
    }

    _emitHealth(MqttHealthStatus.connecting);
    final result = await ensureConnected();
    if (result != MqttConnectResult.success) {
      _ensureReconnectLoopRunning();
    }
    return result;
  }

  Future<void> dispose() async {
    _isDisposed = true;
    _connectionContextGeneration++;
    _desiredConnection = false;
    _hasActiveSessionContext = false;
    _signalReconnectLoop();
    _mqttService.clearCredentials();
    await _lifecycleSub?.cancel();
    await _pauseReasonsController.close();
    await _reconnectSignalController.close();
    await _healthController.close();
    await _sessionInvalidationController.close();
  }

  void _onLifecycleEvent(MqttLifecycleEvent event) {
    if (event == MqttLifecycleEvent.connected) {
      if (!_hasActiveSessionContext || !_desiredConnection) {
        AppLogger.w(
          'MQTT Manager: Rejecting connection without active session',
        );
        _mqttService.disconnect();
        _emitHealth(MqttHealthStatus.disconnected);
        return;
      }
      _reconnectAttempt = 0;
      _emitHealth(MqttHealthStatus.connected);
      return;
    }

    _emitHealth(
      isReconnectPaused
          ? MqttHealthStatus.paused
          : MqttHealthStatus.disconnected,
    );
    if (_desiredConnection && !isReconnectPaused) {
      _ensureReconnectLoopRunning();
    }
  }

  void _ensureReconnectLoopRunning() {
    if (_isDisposed) return;
    if (_reconnectLoopRunning) return;
    if (!_desiredConnection) return;
    if (!_hasActiveSessionContext) return;
    if (_mqttService.isConnected) return;
    if (isReconnectPaused) return;

    _reconnectLoopRunning = true;
    unawaited(_runReconnectLoop());
  }

  Future<void> _runReconnectLoop() async {
    AppLogger.i('MQTT Manager: Reconnect loop started');
    var allowAutoRestart = true;
    try {
      while (!_isDisposed) {
        if (!_desiredConnection) break;

        if (isReconnectPaused) {
          await _waitForReconnectSignal();
          continue;
        }

        if (_mqttService.isConnected) {
          _reconnectAttempt = 0;
          _emitHealth(MqttHealthStatus.connected);
          break;
        }

        _emitHealth(MqttHealthStatus.connecting);
        final generation = _connectionContextGeneration;
        final result = await _runConnectAttempt(generation);

        if (!_isConnectionWorkCurrent(generation)) {
          continue;
        }

        if (result == MqttConnectResult.success) {
          _reconnectAttempt = 0;
          _emitHealth(MqttHealthStatus.connected);
          break;
        }

        if (result == MqttConnectResult.badCredentials) {
          AppLogger.e(
            'MQTT Manager: Reconnect loop stopped due to bad credentials',
          );
          _emitHealth(
            MqttHealthStatus.failed,
            message: 'MQTT credentials were rejected after refresh retry.',
          );
          allowAutoRestart = false;
          break;
        }

        if (result == MqttConnectResult.paused) {
          await _waitForReconnectSignal();
          continue;
        }

        _reconnectAttempt += 1;
        final delay = _computeBackoffDelay(_reconnectAttempt);
        final nextRetryAt = DateTime.now().add(delay);
        _emitHealth(
          MqttHealthStatus.retrying,
          nextRetryAt: nextRetryAt,
          message: 'Reconnect attempt failed.',
        );
        AppLogger.w(
          'MQTT Manager: Reconnect failed, scheduling attempt '
          '${_reconnectAttempt + 1} in ${delay.inSeconds}s',
        );
        await _waitForReconnectSignal(timeout: delay);
      }
    } finally {
      _reconnectLoopRunning = false;
      if (allowAutoRestart &&
          !_isDisposed &&
          _desiredConnection &&
          !isReconnectPaused &&
          !_mqttService.isConnected) {
        _ensureReconnectLoopRunning();
      } else {
        AppLogger.i('MQTT Manager: Reconnect loop stopped');
      }
    }
  }

  Duration _computeBackoffDelay(int attempt) {
    final cappedAttempt = attempt < 1 ? 1 : (attempt > 6 ? 6 : attempt);
    final seconds = 1 << cappedAttempt; // 2s ... 64s
    final jitterMs = DateTime.now().millisecondsSinceEpoch % 700;
    return Duration(seconds: seconds, milliseconds: jitterMs);
  }

  Future<void> _waitForReconnectSignal({Duration? timeout}) async {
    try {
      final signalFuture = _reconnectSignalController.stream.first;
      if (timeout == null) {
        await signalFuture;
        return;
      }
      await Future.any([Future.delayed(timeout), signalFuture]);
    } catch (_) {
      // Ignore signal stream completion during shutdown.
    }
  }

  void _signalReconnectLoop() {
    if (_isDisposed || _reconnectSignalController.isClosed) return;
    _reconnectSignalController.add(null);
  }

  void _emitPauseReasonsChanged() {
    if (_isDisposed || _pauseReasonsController.isClosed) return;
    _pauseReasonsController.add(Set.unmodifiable(_pauseReasons));
  }

  int _replaceSessionCredentials(MqttCredentials credentials) {
    _connectionContextGeneration++;
    _desiredConnection = false;
    _hasActiveSessionContext = true;
    _reconnectAttempt = 0;
    _credentials = null;
    _mqttService.clearCredentials();
    _emitSessionInvalidated();
    _applyCredentials(credentials);
    _signalReconnectLoop();
    return _connectionContextGeneration;
  }

  void _invalidateAccountSession() {
    _connectionContextGeneration++;
    _desiredConnection = false;
    _hasActiveSessionContext = false;
    _reconnectAttempt = 0;
    _credentials = null;
    _signalReconnectLoop();
    _mqttService.clearCredentials();
    _emitSessionInvalidated();
    _emitHealth(MqttHealthStatus.disconnected);
  }

  bool _isConnectionWorkCurrent(int generation) {
    return !_isDisposed &&
        _hasActiveSessionContext &&
        _desiredConnection &&
        generation == _connectionContextGeneration;
  }

  void _emitSessionInvalidated() {
    if (_isDisposed || _sessionInvalidationController.isClosed) return;
    _sessionInvalidationController.add(null);
  }

  void _emitHealth(
    MqttHealthStatus status, {
    DateTime? nextRetryAt,
    String? message,
  }) {
    if (_isDisposed || _healthController.isClosed) return;
    final effectiveStatus = isReconnectPaused
        ? MqttHealthStatus.paused
        : status;
    _health = MqttConnectionHealth(
      status: effectiveStatus,
      pauseReasons: _pauseReasons,
      reconnectAttempt: _reconnectAttempt,
      nextRetryAt: effectiveStatus == MqttHealthStatus.retrying
          ? nextRetryAt
          : null,
      message: message,
      connectionContextGeneration: _connectionContextGeneration,
    );
    _healthController.add(_health);
  }

  String _pauseReasonsDebug() {
    if (_pauseReasons.isEmpty) return '[]';
    return _pauseReasons.map((reason) => reason.label).toList().toString();
  }
}
