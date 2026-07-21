import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

class NotificationHistoryEntry {
  const NotificationHistoryEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.severity,
    required this.data,
    this.userId,
    this.flowId,
    this.deviceId,
    this.incidentId,
    this.ruleId,
    this.targetRoute,
    this.timestamp,
    this.type,
    this.sentAt,
    this.receivedAt,
    this.handledAt,
    this.createdAt,
  });

  factory NotificationHistoryEntry.fromNotification(
    PushNotification notification,
  ) {
    return NotificationHistoryEntry(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      severity: notification.severity,
      data: Map<String, dynamic>.from(notification.data),
      userId: notification.userId,
      flowId: notification.flowId,
      deviceId: notification.deviceId,
      incidentId: notification.incidentId,
      ruleId: notification.ruleId,
      targetRoute: notification.targetRoute,
      timestamp: _parseDate(notification.timestamp),
      type: notification.type,
      sentAt: _parseDate(
        _firstString(notification.data, const ['sent_at', 'sentAt']),
      ),
      receivedAt: _parseDate(
        _firstString(notification.data, const ['received_at', 'receivedAt']),
      ),
      handledAt: _parseDate(
        _firstString(notification.data, const ['handled_at', 'handledAt']),
      ),
      createdAt: _parseDate(
        _firstString(notification.data, const ['created_at', 'createdAt']),
      ),
    );
  }

  final String id;
  final String title;
  final String body;
  final PushNotificationSeverity severity;
  final String? userId;
  final String? flowId;
  final String? deviceId;
  final String? incidentId;
  final String? ruleId;
  final String? targetRoute;
  final DateTime? timestamp;
  final String? type;
  final DateTime? sentAt;
  final DateTime? receivedAt;
  final DateTime? handledAt;
  final DateTime? createdAt;
  final Map<String, dynamic> data;

  bool get isHandled => handledAt != null;
  bool get hasFlowTarget => flowId != null && flowId!.trim().isNotEmpty;

  DateTime? get occurredAt => sentAt ?? timestamp ?? createdAt ?? receivedAt;

  String? get nodeId => _firstString(data, const ['node_id', 'nodeId']);
  String? get moduleId => _firstString(data, const ['module_id', 'moduleId']);
  String? get readingKey =>
      _firstString(data, const ['reading_key', 'readingKey']);
  String? get operatorText => _firstString(data, const ['operator']);
  String? get valueText => _firstString(data, const ['value']);
  String? get thresholdText => _firstString(data, const ['threshold']);

  NotificationHistoryEntry copyWith({
    String? id,
    String? title,
    String? body,
    PushNotificationSeverity? severity,
    String? userId,
    String? flowId,
    String? deviceId,
    String? incidentId,
    String? ruleId,
    String? targetRoute,
    DateTime? timestamp,
    String? type,
    DateTime? sentAt,
    DateTime? receivedAt,
    Object? handledAt = _noChange,
    DateTime? createdAt,
    Map<String, dynamic>? data,
  }) {
    return NotificationHistoryEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      severity: severity ?? this.severity,
      userId: userId ?? this.userId,
      flowId: flowId ?? this.flowId,
      deviceId: deviceId ?? this.deviceId,
      incidentId: incidentId ?? this.incidentId,
      ruleId: ruleId ?? this.ruleId,
      targetRoute: targetRoute ?? this.targetRoute,
      timestamp: timestamp ?? this.timestamp,
      type: type ?? this.type,
      sentAt: sentAt ?? this.sentAt,
      receivedAt: receivedAt ?? this.receivedAt,
      handledAt: identical(handledAt, _noChange)
          ? this.handledAt
          : handledAt as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      data: data ?? this.data,
    );
  }

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  static DateTime? _parseDate(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text)?.toUtc();
  }
}

const Object _noChange = Object();
