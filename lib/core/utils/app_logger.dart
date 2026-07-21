import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

class AppLogger {
  static const String redactedValue = '[REDACTED]';

  static final RegExp _bearerTokenPattern = RegExp(
    r'\bBearer\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );
  static final RegExp _jwtPattern = RegExp(
    r'\b[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b',
  );
  static final RegExp _emailPattern = RegExp(
    r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b',
    caseSensitive: false,
  );
  static final RegExp _sensitiveFieldPattern = RegExp(
    r'''(\b(?:access[_\s-]*token|refresh[_\s-]*token|id[_\s-]*token|fcm[_\s-]*token(?:\s+refreshed)?|csrf[_\s-]*token|api[_\s-]*key|authorization|set-cookie|cookie|password|new[_\s-]*password|passcode|secret|client[_\s-]*secret|private[_\s-]*key|otp|mqtt[_\s-]*(?:password|username|client[_\s-]*id)|(?:device|user|notification|flow)[_\s-]*id|mac[_\s-]*address|user[_\s-]*name|(?:display|full)[_\s-]*name|email)\b["']?\s*(?::|=|=>)\s*)(?:"[^"]*"|'[^']*'|[^,}\]\r\n&|]+)''',
    caseSensitive: false,
  );

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.none,
    ),
  );

  /// Removes common credentials and personal identifiers before log output.
  ///
  /// Callers should still avoid constructing logs from request/response bodies;
  /// this sanitizer is a final guard for accidental interpolation.
  static String sanitize(Object? value) {
    var message = value?.toString() ?? 'null';
    message = message.replaceAll(_bearerTokenPattern, 'Bearer $redactedValue');
    message = message.replaceAll(_jwtPattern, redactedValue);
    message = message.replaceAllMapped(
      _sensitiveFieldPattern,
      (match) => '${match.group(1)}$redactedValue',
    );
    message = message.replaceAll(_emailPattern, redactedValue);
    return message;
  }

  static void i(String message) {
    if (kDebugMode) {
      _logger.i(sanitize(message));
    }
  }

  static void d(String message) {
    if (kDebugMode) {
      _logger.d(sanitize(message));
    }
  }

  static void w(String message) {
    if (kDebugMode) {
      _logger.w(sanitize(message));
    }
  }

  static void e(String message, {dynamic error, StackTrace? stackTrace}) {
    if (kDebugMode) {
      _logger.e(
        sanitize(message),
        error: error == null ? null : sanitize(error),
        stackTrace: stackTrace,
      );
    }
  }
}
