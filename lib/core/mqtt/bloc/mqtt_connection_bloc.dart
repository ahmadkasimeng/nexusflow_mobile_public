import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/entities/mqtt_credentials.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'dart:async';

part 'mqtt_connection_event.dart';
part 'mqtt_connection_state.dart';

/// Global BLoC that owns the entire MQTT connection lifecycle.
///
/// **Responsibilities:**
/// - Expose connect/disconnect events to the UI layer.
/// - Emit connection state updates for presentation listeners.
/// - Delegate refresh/retry orchestration to [MqttConnectionManager].
///
/// **Dependencies (Dependency Inversion):**
/// - [MqttConnectionManager] — application coordinator for MQTT session flow.
class MqttConnectionBloc
    extends Bloc<MqttConnectionEvent, MqttConnectionState> {
  final MqttConnectionManager _connectionManager;
  StreamSubscription<MqttLifecycleEvent>? _lifecycleSub;
  StreamSubscription<Set<MqttPauseReason>>? _pauseReasonsSub;
  StreamSubscription<MqttConnectionHealth>? _healthSub;
  bool _manualDisconnectRequested = false;
  bool _autoReconnectInFlight = false;
  int _operationGeneration = 0;

  MqttConnectionBloc({required MqttConnectionManager connectionManager})
    : _connectionManager = connectionManager,
      super(const MqttDisconnected()) {
    on<MqttConnect>(_onConnect);
    on<MqttDisconnectRequested>(_onDisconnect);
    on<_MqttTransportStateChanged>(_onTransportStateChanged);
    on<_MqttPauseReasonsChanged>(_onPauseReasonsChanged);
    on<_MqttHealthChanged>(_onHealthChanged);
    on<_MqttReconnectRequested>(_onReconnectRequested);
    on<MqttRetryRequested>(_onRetryRequested);

    _lifecycleSub = _connectionManager.lifecycleStream.listen((event) {
      if (isClosed) return;
      add(_MqttTransportStateChanged(event));
    });
    _pauseReasonsSub = _connectionManager.pauseReasonsStream.listen((reasons) {
      if (isClosed) return;
      add(_MqttPauseReasonsChanged(reasons));
    });
    _healthSub = _connectionManager.healthStream.listen((health) {
      if (isClosed) return;
      add(_MqttHealthChanged(health));
    });
  }

  // ─────────────────────────── Event handlers ───────────────────────────

  Future<void> _onConnect(
    MqttConnect event,
    Emitter<MqttConnectionState> emit,
  ) async {
    final operationGeneration = ++_operationGeneration;
    _manualDisconnectRequested = false;
    _autoReconnectInFlight = false;
    emit(const MqttConnecting());

    final result = await _connectionManager.connectWithCredentials(
      event.credentials,
    );
    if (operationGeneration != _operationGeneration ||
        _manualDisconnectRequested) {
      return;
    }

    if (result == MqttConnectResult.success) {
      AppLogger.i('MqttConnectionBloc: Connected successfully');
      emit(const MqttConnected());
      return;
    }

    if (result == MqttConnectResult.badCredentials) {
      emit(
        const MqttConnectionError(
          'MQTT credentials were rejected after refresh retry',
          isPermanent: true,
        ),
      );
      return;
    }

    if (result == MqttConnectResult.paused) {
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    emit(const MqttConnectionError('Failed to connect to MQTT broker'));
  }

  Future<void> _onDisconnect(
    MqttDisconnectRequested event,
    Emitter<MqttConnectionState> emit,
  ) async {
    _operationGeneration++;
    _manualDisconnectRequested = true;
    _autoReconnectInFlight = false;
    _connectionManager.disconnect();
    AppLogger.i('MqttConnectionBloc: Disconnected');
    emit(const MqttDisconnected());
  }

  Future<void> _onTransportStateChanged(
    _MqttTransportStateChanged event,
    Emitter<MqttConnectionState> emit,
  ) async {
    if (event.event == MqttLifecycleEvent.connected) {
      if (_manualDisconnectRequested ||
          !_connectionManager.shouldMaintainConnection) {
        _connectionManager.disconnect();
        if (state is! MqttDisconnected) {
          emit(const MqttDisconnected());
        }
        return;
      }
      if (state is! MqttConnected) {
        AppLogger.i('MqttConnectionBloc: Transport connected');
        emit(const MqttConnected());
      }
      _autoReconnectInFlight = false;
      return;
    }

    // Unexpected transport loss: publish state to UI and trigger reconnect.
    if (_manualDisconnectRequested) {
      AppLogger.d(
        'MqttConnectionBloc: Transport disconnected after manual disconnect',
      );
      emit(const MqttDisconnected());
      return;
    }

    if (_connectionManager.isReconnectPaused) {
      AppLogger.i(
        'MqttConnectionBloc: Transport disconnected while reconnect is paused',
      );
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    AppLogger.w('MqttConnectionBloc: Transport disconnected unexpectedly');
    emit(const MqttConnectionError('MQTT connection lost'));
    emit(const MqttDisconnected());

    if (!_autoReconnectInFlight) {
      _autoReconnectInFlight = true;
      add(_MqttReconnectRequested());
    }
  }

  Future<void> _onReconnectRequested(
    _MqttReconnectRequested event,
    Emitter<MqttConnectionState> emit,
  ) async {
    if (_manualDisconnectRequested) {
      _autoReconnectInFlight = false;
      return;
    }

    if (_connectionManager.isReconnectPaused) {
      _autoReconnectInFlight = false;
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    AppLogger.i('MqttConnectionBloc: Auto-reconnect requested');
    final operationGeneration = _operationGeneration;
    emit(const MqttConnecting());

    final result = await _connectionManager.ensureConnected();
    if (operationGeneration != _operationGeneration ||
        _manualDisconnectRequested) {
      return;
    }
    _autoReconnectInFlight = false;

    if (result == MqttConnectResult.success) {
      emit(const MqttConnected());
      return;
    }

    if (result == MqttConnectResult.badCredentials) {
      emit(
        const MqttConnectionError(
          'MQTT credentials were rejected after refresh retry',
          isPermanent: true,
        ),
      );
      emit(const MqttDisconnected());
      return;
    }

    if (result == MqttConnectResult.paused) {
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    emit(const MqttConnectionError('Failed to reconnect to MQTT broker'));
    emit(const MqttDisconnected());
  }

  Future<void> _onRetryRequested(
    MqttRetryRequested event,
    Emitter<MqttConnectionState> emit,
  ) async {
    final operationGeneration = ++_operationGeneration;
    _autoReconnectInFlight = false;
    if (_manualDisconnectRequested) {
      _manualDisconnectRequested = false;
    }

    if (_connectionManager.isReconnectPaused) {
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    emit(const MqttConnecting());
    final result = await _connectionManager.retryNow(resetBackoff: true);
    if (operationGeneration != _operationGeneration ||
        _manualDisconnectRequested) {
      return;
    }

    if (result == MqttConnectResult.success) {
      emit(const MqttConnected());
      return;
    }

    if (result == MqttConnectResult.paused) {
      emit(MqttPaused(_connectionManager.pauseReasons));
      return;
    }

    if (result == MqttConnectResult.badCredentials) {
      emit(
        const MqttConnectionError(
          'MQTT credentials were rejected after refresh retry',
          isPermanent: true,
        ),
      );
      return;
    }

    emit(const MqttConnectionError('Failed to reconnect to MQTT broker'));
  }

  Future<void> _onPauseReasonsChanged(
    _MqttPauseReasonsChanged event,
    Emitter<MqttConnectionState> emit,
  ) async {
    final reasons = event.reasons;
    if (reasons.isEmpty) {
      if (state is MqttPaused) {
        emit(
          _connectionManager.isConnected
              ? const MqttConnected()
              : const MqttDisconnected(),
        );
      }
      return;
    }

    if (!_connectionManager.isConnected) {
      emit(MqttPaused(reasons));
    }
  }

  Future<void> _onHealthChanged(
    _MqttHealthChanged event,
    Emitter<MqttConnectionState> emit,
  ) async {
    final health = event.health;
    if (health.connectionContextGeneration !=
        _connectionManager.connectionContextGeneration) {
      return;
    }
    if (_manualDisconnectRequested &&
        health.status != MqttHealthStatus.disconnected &&
        health.status != MqttHealthStatus.paused) {
      return;
    }
    switch (health.status) {
      case MqttHealthStatus.connected:
        if (state is! MqttConnected) emit(const MqttConnected());
        break;
      case MqttHealthStatus.connecting:
        if (state is! MqttConnecting) emit(const MqttConnecting());
        break;
      case MqttHealthStatus.paused:
        emit(MqttPaused(health.pauseReasons));
        break;
      case MqttHealthStatus.retrying:
        emit(
          MqttRetrying(
            attempt: health.reconnectAttempt,
            nextRetryAt: health.nextRetryAt,
          ),
        );
        break;
      case MqttHealthStatus.failed:
        emit(
          MqttConnectionError(
            health.message ?? 'MQTT connection failed',
            isPermanent: true,
          ),
        );
        break;
      case MqttHealthStatus.disconnected:
        if (!_manualDisconnectRequested && state is! MqttDisconnected) {
          emit(const MqttDisconnected());
        }
        break;
    }
  }

  @override
  Future<void> close() async {
    await _lifecycleSub?.cancel();
    await _pauseReasonsSub?.cancel();
    await _healthSub?.cancel();
    return super.close();
  }
}
