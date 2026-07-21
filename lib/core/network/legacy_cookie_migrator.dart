import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';

/// Moves cookies from the former plaintext file store into a protected jar.
///
/// The previous app version used `PersistCookieJar(ignoreExpires: true)` at
/// `<application-documents>/.cookies`. The same option is used to locate that
/// exact on-disk layout; the destination jar then reapplies normal expiry
/// handling as the cookies are saved.
final class LegacyCookieMigrator {
  const LegacyCookieMigrator._();

  static const List<String> _relevantPaths = <String>[
    '/',
    '/auth/csrf-token',
    '/auth/refresh',
  ];

  static Future<void> migrate({
    required Directory legacyDirectory,
    required Uri backendOrigin,
    required CookieJar destination,
  }) async {
    if (!await legacyDirectory.exists()) return;

    final legacyJar = PersistCookieJar(
      ignoreExpires: true,
      storage: FileStorage(legacyDirectory.path),
    );

    for (final path in _relevantPaths) {
      final uri = backendOrigin.resolve(path);
      final cookies = await legacyJar.loadForRequest(uri);
      if (cookies.isNotEmpty) {
        await destination.saveFromResponse(uri, cookies);
      }
    }

    await legacyJar.deleteAll();
    if (await legacyDirectory.exists()) {
      await legacyDirectory.delete(recursive: true);
    }
  }
}
