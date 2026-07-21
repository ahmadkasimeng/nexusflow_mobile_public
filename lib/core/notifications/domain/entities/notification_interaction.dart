import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';

enum NotificationInteractionSource {
  localNotification,
  fcmOpenedApp,
  fcmInitialMessage,
}

class NotificationInteraction {
  const NotificationInteraction({
    required this.notification,
    required this.source,
  });

  final PushNotification notification;
  final NotificationInteractionSource source;
}
