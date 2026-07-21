import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists cookie-jar data through the platform-protected secure store.
///
/// Refresh cookies are authentication credentials, so they must not be written
/// as plaintext files in the application documents directory.
final class SecureCookieStorage implements Storage {
  SecureCookieStorage(
    this._secureStorage, {
    this.keyPrefix = 'nexusflow.cookie_jar.',
  });

  final FlutterSecureStorage _secureStorage;
  final String keyPrefix;

  String _storageKey(String key) => '$keyPrefix$key';

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) {
    return _secureStorage.read(key: _storageKey(key));
  }

  @override
  Future<void> write(String key, String value) {
    return _secureStorage.write(key: _storageKey(key), value: value);
  }

  @override
  Future<void> delete(String key) {
    return _secureStorage.delete(key: _storageKey(key));
  }

  @override
  Future<void> deleteAll(List<String> keys) async {
    final storedValues = await _secureStorage.readAll();
    final cookieKeys = storedValues.keys.where(
      (key) => key.startsWith(keyPrefix),
    );

    await Future.wait(cookieKeys.map((key) => _secureStorage.delete(key: key)));
  }
}
