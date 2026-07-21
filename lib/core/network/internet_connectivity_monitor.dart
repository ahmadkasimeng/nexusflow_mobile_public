import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

enum InternetConnectivityStatus { unknown, online, offline }

class InternetConnectivitySnapshot {
  final InternetConnectivityStatus status;
  final bool hasTransport;

  const InternetConnectivitySnapshot({
    required this.status,
    required this.hasTransport,
  });

  bool get isDefinitelyOffline => status == InternetConnectivityStatus.offline;
}

/// Tracks device internet reachability from transport state plus TCP probes.
class InternetConnectivityMonitor {
  final Connectivity _connectivity;
  String _probeHost;
  int _probePort;
  final Duration _probeTimeout;
  final Duration _stabilityDebounce;

  final StreamController<InternetConnectivitySnapshot> _controller =
      StreamController<InternetConnectivitySnapshot>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _debounceTimer;
  InternetConnectivitySnapshot _snapshot = const InternetConnectivitySnapshot(
    status: InternetConnectivityStatus.unknown,
    hasTransport: false,
  );
  bool _isStarted = false;
  bool _isDisposed = false;

  InternetConnectivityMonitor({
    required String probeHost,
    required int probePort,
    Connectivity? connectivity,
    Duration probeTimeout = const Duration(seconds: 3),
    Duration stabilityDebounce = const Duration(milliseconds: 1200),
  }) : _probeHost = probeHost,
       _probePort = probePort,
       _connectivity = connectivity ?? Connectivity(),
       _probeTimeout = probeTimeout,
       _stabilityDebounce = stabilityDebounce;

  InternetConnectivitySnapshot get snapshot => _snapshot;
  Stream<InternetConnectivitySnapshot> get stream => _controller.stream;

  void updateProbeEndpoint({required String host, required int port}) {
    if (_probeHost == host && _probePort == port) return;

    AppLogger.i('InternetConnectivityMonitor: probe configuration updated');
    _probeHost = host;
    _probePort = port;

    if (_isStarted && !_isDisposed) {
      unawaited(_checkNow());
    }
  }

  Future<void> start() async {
    if (_isStarted || _isDisposed) return;
    _isStarted = true;

    final initialResults = await _connectivity.checkConnectivity();
    _scheduleEvaluation(initialResults);

    _connectivitySub = _connectivity.onConnectivityChanged.listen(
      _scheduleEvaluation,
      onError: (Object _, StackTrace stackTrace) {
        AppLogger.e(
          'InternetConnectivityMonitor: stream error',
          stackTrace: stackTrace,
        );
      },
    );
  }

  Future<void> stop() async {
    _isStarted = false;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    await _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await stop();
    await _controller.close();
  }

  Future<void> _checkNow() async {
    final results = await _connectivity.checkConnectivity();
    await _evaluateConnectivity(results);
  }

  void _scheduleEvaluation(List<ConnectivityResult> results) {
    if (_isDisposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_stabilityDebounce, () async {
      await _evaluateConnectivity(results);
    });
  }

  Future<void> _evaluateConnectivity(List<ConnectivityResult> results) async {
    if (_isDisposed) return;

    final hasTransport = results.any(
      (result) => result != ConnectivityResult.none,
    );
    if (!hasTransport) {
      _emit(
        const InternetConnectivitySnapshot(
          status: InternetConnectivityStatus.offline,
          hasTransport: false,
        ),
      );
      return;
    }

    final hasInternet = await _hasInternetReachability();
    if (_isDisposed) return;

    _emit(
      InternetConnectivitySnapshot(
        status: hasInternet
            ? InternetConnectivityStatus.online
            : InternetConnectivityStatus.offline,
        hasTransport: true,
      ),
    );
  }

  Future<bool> _hasInternetReachability() async {
    if (await _probeTcp(_probeHost, _probePort)) return true;
    return _probeTcp('1.1.1.1', 53);
  }

  Future<bool> _probeTcp(String host, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: _probeTimeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  void _emit(InternetConnectivitySnapshot snapshot) {
    if (_snapshot.status == snapshot.status &&
        _snapshot.hasTransport == snapshot.hasTransport) {
      return;
    }

    _snapshot = snapshot;
    if (!_isDisposed && !_controller.isClosed) {
      _controller.add(snapshot);
    }
  }
}
