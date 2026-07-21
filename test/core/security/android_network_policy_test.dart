import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('main Android policy denies cleartext except the ESP setup address', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final policy = File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync();

    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(
      manifest,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    expect(policy, contains('<base-config cleartextTrafficPermitted="false"'));
    expect(
      RegExp(
        'domain-config cleartextTrafficPermitted="true"',
      ).allMatches(policy),
      hasLength(1),
    );
    expect(policy, contains('>192.168.4.1</domain>'));
  });

  test('broad cleartext override exists only in the debug source set', () {
    final debugPolicy = File(
      'android/app/src/debug/res/xml/network_security_config.xml',
    );
    final profilePolicy = File(
      'android/app/src/profile/res/xml/network_security_config.xml',
    );

    expect(
      debugPolicy.readAsStringSync(),
      contains('cleartextTrafficPermitted="true"'),
    );
    expect(profilePolicy.existsSync(), isFalse);
  });
}
