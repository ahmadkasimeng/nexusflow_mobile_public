import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/push_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';

class NotificationSessionLifecycleImpl implements NotificationSessionLifecycle {
  NotificationSessionLifecycleImpl({
    required NotificationSyncService notificationSyncService,
    required PushNotificationService pushNotificationService,
    required LocalNotificationService localNotificationService,
  }) : _notificationSyncService = notificationSyncService,
       _pushNotificationService = pushNotificationService,
       _localNotificationService = localNotificationService;

  final NotificationSyncService _notificationSyncService;
  final PushNotificationService _pushNotificationService;
  final LocalNotificationService _localNotificationService;

  @override
  Future<void> activateUser(String userId) async {
    Object? firstError;
    StackTrace? firstStackTrace;
    var userChanged = true;

    try {
      userChanged = await _notificationSyncService.activateUser(userId);
    } catch (error, stackTrace) {
      firstError = error;
      firstStackTrace = stackTrace;
    }

    // If activation failed, fail closed and remove anything that may belong to
    // the previous identity. An unchanged, healthy session keeps its tray and
    // pending launch interaction intact across an ordinary app restart.
    if (userChanged || firstError != null) {
      _pushNotificationService.clearPendingInteractions();
      try {
        await _localNotificationService.cancelAll();
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }

    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }

  @override
  Future<void> clearSessionData() async {
    Object? firstError;
    StackTrace? firstStackTrace;

    try {
      await _notificationSyncService.clearSessionData();
    } catch (error, stackTrace) {
      firstError = error;
      firstStackTrace = stackTrace;
    }

    // Memory and the OS tray are independent of Hive, so always purge them
    // even when a storage operation failed.
    _pushNotificationService.clearPendingInteractions();
    try {
      await _localNotificationService.cancelAll();
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }

    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }
}
