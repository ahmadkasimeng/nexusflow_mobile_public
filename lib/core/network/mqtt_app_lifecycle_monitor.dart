import 'package:flutter/widgets.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';

/// Maps app foreground/background lifecycle to MQTT reconnect policy.
///
/// Behavior:
/// - While app is not foreground, reconnect attempts are paused.
/// - While app is foreground again, reconnect is resumed immediately.
class MqttAppLifecycleMonitor with WidgetsBindingObserver {
  final MqttConnectionManager _connectionManager;
  bool _isStarted = false;
  bool _isDisposed = false;

  MqttAppLifecycleMonitor({required MqttConnectionManager connectionManager})
    : _connectionManager = connectionManager;

  void start() {
    if (_isStarted || _isDisposed) return;
    _isStarted = true;
    WidgetsBinding.instance.addObserver(this);
    _applyState(WidgetsBinding.instance.lifecycleState);
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    if (_isStarted) {
      WidgetsBinding.instance.removeObserver(this);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _applyState(state);
  }

  void _applyState(AppLifecycleState? state) {
    if (_isDisposed || state == null) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _connectionManager.resumeReconnection(
          MqttPauseReason.appNotForeground,
          resetBackoff: true,
        );
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _connectionManager.pauseReconnection(MqttPauseReason.appNotForeground);
        break;
    }
  }
}
