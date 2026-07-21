import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';

class _MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  test('cancelAll removes notifications displayed by the OS', () async {
    final plugin = _MockFlutterLocalNotificationsPlugin();
    when(() => plugin.cancelAll()).thenAnswer((_) async {});
    final service = LocalNotificationService(plugin: plugin);

    await service.cancelAll();

    verify(() => plugin.cancelAll()).called(1);
  });
}
