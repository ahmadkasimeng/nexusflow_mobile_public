import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/network/legacy_cookie_migrator.dart';

void main() {
  late Directory temporaryDirectory;
  late Directory legacyCookieDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'nexusflow_cookie_migration_',
    );
    legacyCookieDirectory = Directory(
      '${temporaryDirectory.path}${Platform.pathSeparator}.cookies',
    );
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('moves a legacy refresh cookie and removes plaintext files', () async {
    final backendOrigin = Uri.parse('https://api.example.com');
    final refreshUri = backendOrigin.resolve('/auth/refresh');
    final legacyJar = PersistCookieJar(
      ignoreExpires: true,
      storage: FileStorage(legacyCookieDirectory.path),
    );
    final refreshCookie = Cookie('refresh_token', 'credential')
      ..httpOnly = true
      ..secure = true
      ..path = '/auth/refresh'
      ..expires = DateTime.now().toUtc().add(const Duration(hours: 1));
    await legacyJar.saveFromResponse(refreshUri, [refreshCookie]);

    final destination = DefaultCookieJar();
    await LegacyCookieMigrator.migrate(
      legacyDirectory: legacyCookieDirectory,
      backendOrigin: backendOrigin,
      destination: destination,
    );

    final migrated = await destination.loadForRequest(refreshUri);
    expect(migrated, hasLength(1));
    expect(migrated.single.name, 'refresh_token');
    expect(migrated.single.value, 'credential');
    expect(await legacyCookieDirectory.exists(), isFalse);
  });

  test('does nothing when the legacy directory is absent', () async {
    await LegacyCookieMigrator.migrate(
      legacyDirectory: legacyCookieDirectory,
      backendOrigin: Uri.parse('https://api.example.com'),
      destination: DefaultCookieJar(),
    );

    expect(await legacyCookieDirectory.exists(), isFalse);
  });
}
