/// Canonicalizes API URLs for session-origin comparisons.
///
/// A session origin consists only of the lower-cased HTTP(S) scheme and host
/// plus the effective port. Paths, queries, fragments, and a spelling such as
/// an explicit default port do not change an origin.
abstract final class SessionOrigin {
  static String canonicalize(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw FormatException('Session origin must be an absolute HTTP(S) URL.');
    }

    final scheme = uri.scheme.toLowerCase();
    final effectivePort = uri.hasPort
        ? uri.port
        : (scheme == 'https' ? 443 : 80);
    if (effectivePort < 1 || effectivePort > 65535) {
      throw FormatException('Session origin contains an invalid port.');
    }

    return Uri(
      scheme: scheme,
      host: uri.host.toLowerCase(),
      port: effectivePort,
    ).origin;
  }

  static bool isSame(String left, String right) =>
      canonicalize(left) == canonicalize(right);
}
