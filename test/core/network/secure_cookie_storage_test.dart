import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/network/secure_cookie_storage.dart';

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late _MockFlutterSecureStorage secureStorage;
  late SecureCookieStorage storage;

  setUp(() {
    secureStorage = _MockFlutterSecureStorage();
    storage = SecureCookieStorage(secureStorage);
  });

  test('namespaces reads and writes', () async {
    when(
      () => secureStorage.write(
        key: 'nexusflow.cookie_jar.session',
        value: 'encrypted-by-platform-storage',
      ),
    ).thenAnswer((_) async {});
    when(
      () => secureStorage.read(key: 'nexusflow.cookie_jar.session'),
    ).thenAnswer((_) async => 'encrypted-by-platform-storage');

    await storage.write('session', 'encrypted-by-platform-storage');
    final value = await storage.read('session');

    expect(value, 'encrypted-by-platform-storage');
    verify(
      () => secureStorage.write(
        key: 'nexusflow.cookie_jar.session',
        value: 'encrypted-by-platform-storage',
      ),
    ).called(1);
  });

  test('deleteAll removes only cookie-jar entries', () async {
    when(() => secureStorage.readAll()).thenAnswer(
      (_) async => {
        'nexusflow.cookie_jar.session': 'cookie',
        'nexusflow.cookie_jar..index': 'index',
        'auth_access_token': 'access-token',
      },
    );
    when(
      () => secureStorage.delete(key: any(named: 'key')),
    ).thenAnswer((_) async {});

    await storage.deleteAll(const []);

    verify(
      () => secureStorage.delete(key: 'nexusflow.cookie_jar.session'),
    ).called(1);
    verify(
      () => secureStorage.delete(key: 'nexusflow.cookie_jar..index'),
    ).called(1);
    verifyNever(() => secureStorage.delete(key: 'auth_access_token'));
  });
}
