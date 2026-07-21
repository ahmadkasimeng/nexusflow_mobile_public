import 'dart:async';

import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/network/internet_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

/// Bridges device connectivity signals into MQTT pause/resume policy.
///
/// This class only controls the `noInternet` pause reason; other reasons
/// (for example provisioning) remain independent and can coexist.
class MqttConnectivityMonitor {
  final MqttConnectionManager _connectionManager;
  final InternetConnectivityMonitor _internetConnectivityMonitor;

  StreamSubscription<InternetConnectivitySnapshot>? _connectivitySub;
  bool _isStarted = false;
  bool _isDisposed = false;

  MqttConnectivityMonitor({
    required MqttConnectionManager connectionManager,
    required InternetConnectivityMonitor internetConnectivityMonitor,
  }) : _connectionManager = connectionManager,
       _internetConnectivityMonitor = internetConnectivityMonitor;

  void updateProbeEndpoint({required String host, required int port}) {
    _internetConnectivityMonitor.updateProbeEndpoint(host: host, port: port);
  }

  Future<void> start() async {
    if (_isStarted || _isDisposed) return;
    _isStarted = true;

    await _internetConnectivityMonitor.start();
    _applySnapshot(_internetConnectivityMonitor.snapshot);

    _connectivitySub = _internetConnectivityMonitor.stream.listen(
      _applySnapshot,
      onError: (Object _, StackTrace stackTrace) {
        AppLogger.e(
          'MQTT ConnectivityMonitor: stream error',
          stackTrace: stackTrace,
        );
      },
    );
  }

  Future<void> stop() async {
    _isStarted = false;
    await _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await stop();
  }

  void _applySnapshot(InternetConnectivitySnapshot snapshot) {
    if (_isDisposed) return;
    if (snapshot.status == InternetConnectivityStatus.unknown) return;

    if (snapshot.status == InternetConnectivityStatus.offline) {
      _connectionManager.pauseReconnection(MqttPauseReason.noInternet);
      AppLogger.i(
        snapshot.hasTransport
            ? 'MQTT ConnectivityMonitor: internet unreachable -> paused'
            : 'MQTT ConnectivityMonitor: offline transport detected -> paused',
      );
      return;
    }

    _connectionManager.resumeReconnection(MqttPauseReason.noInternet);
    AppLogger.i('MQTT ConnectivityMonitor: internet reachable -> resumed');
  }
}
