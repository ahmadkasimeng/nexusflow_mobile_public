import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/local_notification_service.dart';
import 'package:nexusflow_mobile/core/notifications/data/services/notification_sync_service.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_notification_token_provider.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

class PushNotificationService implements PushNotificationTokenProvider {
  PushNotificationService({
    FirebaseMessaging? firebaseMessaging,
    required LocalNotificationService localNotificationService,
    required NotificationSyncService notificationSyncService,
    NotificationInteractionBuffer? interactionBuffer,
  }) : _firebaseMessaging = firebaseMessaging ?? FirebaseMessaging.instance,
       _localNotificationService = localNotificationService,
       _notificationSyncService = notificationSyncService,
       _interactionBuffer =
           interactionBuffer ?? NotificationInteractionBuffer();

  final FirebaseMessaging _firebaseMessaging;
  final LocalNotificationService _localNotificationService;
  final NotificationSyncService _notificationSyncService;
  final StreamController<NotificationInteraction> _interactionsController =
      StreamController<NotificationInteraction>.broadcast();
  final NotificationInteractionBuffer _interactionBuffer;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  bool _initialized = false;

  Stream<NotificationInteraction> get interactions =>
      _interactionsController.stream;

  Stream<String> get tokenRefreshes => _firebaseMessaging.onTokenRefresh;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _localNotificationService.initialize(onInteraction: _emitInteraction);
    await requestPermission();
    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _subscriptions.add(
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedMessage),
    );
    await _handleInitialMessage();
  }

  Future<NotificationSettings> requestPermission() async {
    final settings = await _firebaseMessaging.requestPermission();
    AppLogger.i(
      'Notification permission status: ${settings.authorizationStatus.name}',
    );
    return settings;
  }

  @override
  Future<String?> getToken() => _firebaseMessaging.getToken();

  List<NotificationInteraction> takePendingInteractions() {
    return _interactionBuffer.takeAll();
  }

  /// Drops notification taps that were queued before the active user changed.
  void clearPendingInteractions() => _interactionBuffer.clear();

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _interactionsController.close();
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = PushNotificationPayloadModel.fromRemoteMessage(
      message,
    );
    AppLogger.i('Foreground notification received');
    final accepted = await _notificationSyncService.persistIncomingNotification(
      notification,
    );
    if (!accepted) {
      AppLogger.w('Discarding notification outside the active user session');
      return;
    }
    await _localNotificationService.show(notification);
    unawaited(_notificationSyncService.flushPendingReceipts());
  }

  void _handleOpenedMessage(RemoteMessage message) {
    final notification = PushNotificationPayloadModel.fromRemoteMessage(
      message,
    );
    AppLogger.i('Background notification opened');
    _emitInteraction(
      NotificationInteraction(
        notification: notification,
        source: NotificationInteractionSource.fcmOpenedApp,
      ),
    );
  }

  Future<void> _handleInitialMessage() async {
    final message = await _firebaseMessaging.getInitialMessage();
    if (message == null) return;

    final notification = PushNotificationPayloadModel.fromRemoteMessage(
      message,
    );
    AppLogger.i('Initial notification opened');
    _emitInteraction(
      NotificationInteraction(
        notification: notification,
        source: NotificationInteractionSource.fcmInitialMessage,
      ),
    );
  }

  void _emitInteraction(NotificationInteraction interaction) {
    if (!_interactionsController.hasListener) {
      _interactionBuffer.add(interaction);
    }
    if (!_interactionsController.isClosed) {
      _interactionsController.add(interaction);
    }
  }
}

/// Small explicit buffer so account-bound interactions can be purged and
/// tested independently of Firebase platform streams.
class NotificationInteractionBuffer {
  final List<NotificationInteraction> _items = [];

  void add(NotificationInteraction interaction) => _items.add(interaction);

  List<NotificationInteraction> takeAll() {
    final copy = List<NotificationInteraction>.from(_items);
    _items.clear();
    return copy;
  }

  void clear() => _items.clear();
}
