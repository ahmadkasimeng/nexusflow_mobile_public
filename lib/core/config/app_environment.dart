import 'package:flutter/foundation.dart';

/// Build-time application configuration.
///
/// Supply values with `--dart-define-from-file=config/environment.json`.
/// Production builds deliberately have no baked-in backend address.
abstract final class AppEnvironment {
  static const String _configuredApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  /// Enables development-only HTTP API and plaintext MQTT connections.
  ///
  /// This is intentionally false unless the build explicitly opts in.
  static const bool _allowInsecureLocalModeFlag = bool.fromEnvironment(
    'ALLOW_INSECURE_LOCAL_MODE',
    defaultValue: false,
  );

  /// Insecure development transports can only be enabled in a debug build,
  /// even if the build flag is supplied accidentally elsewhere.
  static bool get allowInsecureLocalMode =>
      _allowInsecureLocalModeFlag && kDebugMode;

  static String get apiBaseUrl =>
      validateBackendUrl(_configuredApiBaseUrl, settingName: 'API_BASE_URL');

  /// Resolves either the build-time HTTPS API or an explicitly enabled local
  /// development endpoint.
  static String resolveApiBaseUrl({
    required bool useLocalServer,
    String? customBaseUrl,
  }) {
    if (!useLocalServer) return apiBaseUrl;

    if (!allowInsecureLocalMode) {
      throw const FormatException(
        'Local server mode is disabled for this build. Rebuild with '
        'ALLOW_INSECURE_LOCAL_MODE=true only for trusted development networks.',
      );
    }

    return validateBackendUrl(
      customBaseUrl ?? '',
      allowInsecureHttp: true,
      requireLocalHost: true,
      settingName: 'Local API URL',
    );
  }

  /// Validates and normalizes an HTTP(S) backend origin.
  ///
  /// HTTP is accepted only when the caller has explicitly enabled it. When
  /// [requireLocalHost] is set, the host must also be loopback, link-local, a
  /// private-network address, or a `.local` hostname.
  static String validateBackendUrl(
    String value, {
    bool allowInsecureHttp = false,
    bool requireLocalHost = false,
    String settingName = 'Backend URL',
  }) {
    final candidate = value.trim();
    if (candidate.isEmpty) {
      throw FormatException(
        '$settingName is missing. Supply it with '
        '--dart-define-from-file=config/environment.json.',
      );
    }

    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw FormatException(
        '$settingName must be an HTTP(S) origin without credentials, a path, '
        'a query, or a fragment.',
      );
    }

    try {
      if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
        throw const FormatException();
      }
    } on FormatException {
      throw FormatException('$settingName contains an invalid port.');
    }

    if (uri.scheme != 'https') {
      if (uri.scheme != 'http' || !allowInsecureHttp) {
        throw FormatException('$settingName must use HTTPS.');
      }
      if (requireLocalHost && !_isLocalHost(uri.host)) {
        throw FormatException(
          '$settingName may use HTTP only for a private or loopback host.',
        );
      }
    } else if (requireLocalHost && !_isLocalHost(uri.host)) {
      throw FormatException('$settingName must point to a local host.');
    }

    return candidate.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Validates the backend address written into an ESP32 configuration.
  /// Secure remote origins are always allowed; HTTP is restricted to local
  /// development hosts and requires the build-time opt-in.
  static String validateProvisionedDeviceBackendUrl(String value) {
    final scheme = Uri.tryParse(value.trim())?.scheme;
    return validateBackendUrl(
      value,
      allowInsecureHttp: allowInsecureLocalMode,
      requireLocalHost: scheme == 'http',
    );
  }

  static void validateMqttTransport({
    required String host,
    required bool useTls,
  }) {
    if (useTls) return;
    if (!allowInsecureLocalMode) {
      throw StateError(
        'MQTT TLS is required unless insecure local mode is enabled in a '
        'debug build.',
      );
    }
    if (!_isLocalHost(host.trim())) {
      throw const FormatException(
        'Plaintext MQTT is permitted only for a private or loopback host.',
      );
    }
  }

  static bool _isLocalHost(String host) {
    final normalized = host.toLowerCase();
    if (normalized == 'localhost' || normalized.endsWith('.local')) return true;

    final octets = normalized.split('.');
    if (octets.length == 4) {
      final values = octets.map(int.tryParse).toList(growable: false);
      if (values.any((value) => value == null || value < 0 || value > 255)) {
        return false;
      }
      final first = values[0]!;
      final second = values[1]!;
      return first == 10 ||
          first == 127 ||
          (first == 169 && second == 254) ||
          (first == 172 && second >= 16 && second <= 31) ||
          (first == 192 && second == 168);
    }

    return _isLocalIpv6Address(normalized);
  }

  /// Accepts only syntactically valid IPv6 literals in the loopback,
  /// unique-local (fc00::/7), or link-local (fe80::/10) ranges.
  ///
  /// Checking prefixes on an arbitrary hostname is unsafe: a public hostname
  /// such as `fdomain.example` also starts with `fd`.
  static bool _isLocalIpv6Address(String host) {
    if (!host.contains(':') || host.contains('%')) return false;

    final parsed = Uri.tryParse('http://[$host]');
    if (parsed == null || parsed.host.toLowerCase() != host) return false;
    if (host == '::1') return true;

    final firstHextet = host.split(':').first;
    final firstWord = int.tryParse(firstHextet, radix: 16);
    if (firstWord == null) return false;

    return (firstWord & 0xfe00) == 0xfc00 || (firstWord & 0xffc0) == 0xfe80;
  }
}
