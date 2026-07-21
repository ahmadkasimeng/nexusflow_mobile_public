import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

abstract class StartupConnectivityChecker {
  Future<bool> hasInternet();
}

class SocketStartupConnectivityChecker implements StartupConnectivityChecker {
  SocketStartupConnectivityChecker({
    required Uri apiEndpoint,
    Connectivity? connectivity,
    Duration timeout = const Duration(seconds: 3),
  }) : _apiEndpoint = apiEndpoint,
       _connectivity = connectivity ?? Connectivity(),
       _timeout = timeout;

  final Uri _apiEndpoint;
  final Connectivity _connectivity;
  final Duration _timeout;

  @override
  Future<bool> hasInternet() async {
    final transports = await _connectivity.checkConnectivity();
    final hasTransport = transports.any(
      (transport) => transport != ConnectivityResult.none,
    );
    if (!hasTransport) return false;

    final apiPort = _apiEndpoint.hasPort
        ? _apiEndpoint.port
        : _apiEndpoint.scheme == 'https'
        ? 443
        : 80;
    if (await _probeTcp(_apiEndpoint.host, apiPort)) return true;
    return _probeTcp('1.1.1.1', 53);
  }

  Future<bool> _probeTcp(String host, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: _timeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }
}
