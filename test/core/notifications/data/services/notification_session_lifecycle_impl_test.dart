import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_session_lifecycle_impl.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';

class _MockNotificationSyncService extends Mock
    implements NotificationSyncService {}

class _MockPushNotificationService extends Mock
    implements PushNotificationService {}

class _MockLocalNotificationService extends Mock
    implements LocalNotificationService {}

void main() {
  late _MockNotificationSyncService syncService;
  late _MockPushNotificationService pushService;
  late _MockLocalNotificationService localNotificationService;
  late NotificationSessionLifecycleImpl lifecycle;

  setUp(() {
    syncService = _MockNotificationSyncService();
    pushService = _MockPushNotificationService();
    localNotificationService = _MockLocalNotificationService();
    when(() => pushService.clearPendingInteractions()).thenReturn(null);
    when(() => localNotificationService.cancelAll()).thenAnswer((_) async {});
    lifecycle = NotificationSessionLifecycleImpl(
      notificationSyncService: syncService,
      pushNotificationService: pushService,
      localNotificationService: localNotificationService,
    );
  });

  test(
    'clear purges memory and OS tray even when Hive cleanup fails',
    () async {
      when(
        () => syncService.clearSessionData(),
      ).thenThrow(StateError('Hive unavailable'));

      await expectLater(lifecycle.clearSessionData(), throwsStateError);

      verify(() => pushService.clearPendingInteractions()).called(1);
      verify(() => localNotificationService.cancelAll()).called(1);
    },
  );

  test(
    'account change clears pending interactions and displayed alerts',
    () async {
      when(
        () => syncService.activateUser('user-b'),
      ).thenAnswer((_) async => true);

      await lifecycle.activateUser('user-b');

      verify(() => pushService.clearPendingInteractions()).called(1);
      verify(() => localNotificationService.cancelAll()).called(1);
    },
  );

  test('unchanged account preserves its pending launch interaction', () async {
    when(
      () => syncService.activateUser('user-a'),
    ).thenAnswer((_) async => false);

    await lifecycle.activateUser('user-a');

    verifyNever(() => pushService.clearPendingInteractions());
    verifyNever(() => localNotificationService.cancelAll());
  });

  test('failed activation still purges memory and OS tray', () async {
    when(
      () => syncService.activateUser('user-b'),
    ).thenThrow(StateError('Hive unavailable'));

    await expectLater(lifecycle.activateUser('user-b'), throwsStateError);

    verify(() => pushService.clearPendingInteractions()).called(1);
    verify(() => localNotificationService.cancelAll()).called(1);
  });
}
