import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';

class _MockFirebaseMessaging extends Mock implements FirebaseMessaging {}

class _MockLocalNotificationService extends Mock
    implements LocalNotificationService {}

class _MockNotificationSyncService extends Mock
    implements NotificationSyncService {}

void main() {
  test('session purge clears interactions queued without a listener', () {
    final buffer = NotificationInteractionBuffer();
    final service = PushNotificationService(
      firebaseMessaging: _MockFirebaseMessaging(),
      localNotificationService: _MockLocalNotificationService(),
      notificationSyncService: _MockNotificationSyncService(),
      interactionBuffer: buffer,
    );
    buffer.add(
      NotificationInteraction(
        notification: PushNotificationPayloadModel.fromMap({
          'notification_id': 'a-1',
          'user_id': 'user-a',
          'title': 'Private alert',
          'body': 'User A payload',
        }),
        source: NotificationInteractionSource.fcmOpenedApp,
      ),
    );

    service.clearPendingInteractions();

    expect(service.takePendingInteractions(), isEmpty);
  });
}
