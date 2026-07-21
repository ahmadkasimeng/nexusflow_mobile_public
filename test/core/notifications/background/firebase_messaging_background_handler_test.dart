import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('background isolate never opens Hive or re-displays payloads', () async {
    final source = await File(
      'lib/core/notifications/background/'
      'firebase_messaging_background_handler.dart',
    ).readAsString();

    expect(source, isNot(contains('NotificationLocalStore')));
    expect(source, isNot(contains('LocalNotificationService')));
    expect(source, isNot(contains('persistReceivedNotification')));
    expect(source, isNot(contains('.show(')));
    expect(source, contains('recovers missed notifications from the backend'));
  });
}
