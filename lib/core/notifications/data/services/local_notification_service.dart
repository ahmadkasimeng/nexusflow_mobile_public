import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/notification_interaction.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

class LocalNotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String criticalChannelId = 'iot_critical';
  static const String warningChannelId = 'iot_warning';
  static const String infoChannelId = 'iot_info';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _checkedLaunchDetails = false;
  void Function(NotificationInteraction interaction)? _onInteraction;

  Future<void> initialize({
    void Function(NotificationInteraction interaction)? onInteraction,
  }) async {
    if (onInteraction != null) {
      _onInteraction = onInteraction;
    }
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      ),
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    await _createAndroidChannels();
    _initialized = true;
    await _handleLaunchFromLocalNotification();
  }

  Future<void> show(PushNotification notification) async {
    await initialize();

    final androidDetails = _androidDetailsFor(
      notification.severity,
      notification.body,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _plugin.show(
      id: _stableNotificationId(notification.id),
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      ),
      payload: PushNotificationPayloadModel.fromEntity(
        notification,
      ).toPayload(),
    );
  }

  /// Removes notification payloads still displayed by the operating system.
  Future<void> cancelAll() => _plugin.cancelAll();

  Future<void> _createAndroidChannels() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        criticalChannelId,
        'Critical Alerts',
        description: 'Danger conditions and safety alerts',
        importance: Importance.high,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        warningChannelId,
        'Warnings',
        description: 'Conditions that need attention',
        importance: Importance.defaultImportance,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        infoChannelId,
        'Info',
        description: 'General NexusFlow updates',
        importance: Importance.low,
      ),
    );
  }

  AndroidNotificationDetails _androidDetailsFor(
    PushNotificationSeverity severity,
    String body,
  ) {
    final channel = _androidChannelFor(severity);
    final isCritical = severity == PushNotificationSeverity.critical;
    final isInfo = severity == PushNotificationSeverity.info;

    return AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: channel.importance,
      priority: isCritical
          ? Priority.high
          : isInfo
          ? Priority.low
          : Priority.defaultPriority,
      category: isCritical
          ? AndroidNotificationCategory.alarm
          : AndroidNotificationCategory.status,
      styleInformation: BigTextStyleInformation(body),
    );
  }

  ({String id, String name, String description, Importance importance})
  _androidChannelFor(PushNotificationSeverity severity) {
    return switch (severity) {
      PushNotificationSeverity.critical => (
        id: criticalChannelId,
        name: 'Critical Alerts',
        description: 'Danger conditions and safety alerts',
        importance: Importance.high,
      ),
      PushNotificationSeverity.warning => (
        id: warningChannelId,
        name: 'Warnings',
        description: 'Conditions that need attention',
        importance: Importance.defaultImportance,
      ),
      PushNotificationSeverity.info => (
        id: infoChannelId,
        name: 'Info',
        description: 'General NexusFlow updates',
        importance: Importance.low,
      ),
    };
  }

  Future<void> _handleLaunchFromLocalNotification() async {
    if (_checkedLaunchDetails || _onInteraction == null) return;
    _checkedLaunchDetails = true;

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final response = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp != true || response == null) {
      return;
    }

    _emitInteractionFromPayload(response.payload);
  }

  void _handleNotificationResponse(NotificationResponse response) {
    _emitInteractionFromPayload(response.payload);
  }

  void _emitInteractionFromPayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;

    try {
      final notification = PushNotificationPayloadModel.fromPayload(payload);
      _onInteraction?.call(
        NotificationInteraction(
          notification: notification,
          source: NotificationInteractionSource.localNotification,
        ),
      );
    } catch (_, stackTrace) {
      AppLogger.e(
        'Failed to decode local notification payload',
        stackTrace: stackTrace,
      );
    }
  }

  int _stableNotificationId(String id) => id.hashCode & 0x7fffffff;
}
