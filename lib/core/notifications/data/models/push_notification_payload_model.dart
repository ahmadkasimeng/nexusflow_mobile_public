import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

class PushNotificationPayloadModel extends PushNotification {
  PushNotificationPayloadModel({
    required super.id,
    required super.title,
    required super.body,
    required super.severity,
    required super.data,
    super.userId,
    super.flowId,
    super.deviceId,
    super.nodeId,
    super.moduleId,
    super.incidentId,
    super.ruleId,
    super.targetRoute,
    super.timestamp,
    super.type,
  });

  factory PushNotificationPayloadModel.fromRemoteMessage(
    RemoteMessage message,
  ) {
    return PushNotificationPayloadModel.fromMap(
      message.data,
      fallbackId: message.messageId,
      fallbackTitle: message.notification?.title,
      fallbackBody: message.notification?.body,
    );
  }

  factory PushNotificationPayloadModel.fromMap(
    Map<String, dynamic> data, {
    String? fallbackId,
    String? fallbackTitle,
    String? fallbackBody,
  }) {
    final severity = PushNotificationSeverity.fromRaw(data['severity']);
    final normalizedData = Map<String, dynamic>.from(data);
    final id =
        _firstString(normalizedData, const [
          'notification_id',
          'notificationId',
          'alertId',
          'id',
        ]) ??
        fallbackId ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final title =
        _firstString(normalizedData, const ['title']) ??
        fallbackTitle ??
        _defaultTitle(severity);
    final body =
        _firstString(normalizedData, const ['body', 'message']) ??
        fallbackBody ??
        'A NexusFlow notification was received.';
    final userId = _firstString(normalizedData, const ['user_id', 'userId']);
    final flowId = _firstString(normalizedData, const ['flow_id', 'flowId']);
    final deviceId = _firstString(normalizedData, const [
      'device_id',
      'deviceId',
    ]);
    final nodeId = _firstString(normalizedData, const ['node_id', 'nodeId']);
    final moduleId = _firstString(normalizedData, const [
      'module_id',
      'moduleId',
    ]);
    final incidentId = _firstString(normalizedData, const [
      'incident_id',
      'incidentId',
    ]);
    final ruleId = _firstString(normalizedData, const ['rule_id', 'ruleId']);
    final targetRoute = _firstString(normalizedData, const [
      'target_route',
      'targetRoute',
    ]);
    final timestamp = _firstString(normalizedData, const ['timestamp']);
    final type = _firstString(normalizedData, const ['type']);

    normalizedData
      ..putIfAbsent('notification_id', () => id)
      ..putIfAbsent('notificationId', () => id)
      ..putIfAbsent('title', () => title)
      ..putIfAbsent('body', () => body)
      ..putIfAbsent('severity', () => severity.rawValue);

    if (userId != null) {
      normalizedData
        ..putIfAbsent('user_id', () => userId)
        ..putIfAbsent('userId', () => userId);
    }
    if (flowId != null) {
      normalizedData
        ..putIfAbsent('flow_id', () => flowId)
        ..putIfAbsent('flowId', () => flowId);
    }
    if (deviceId != null) {
      normalizedData
        ..putIfAbsent('device_id', () => deviceId)
        ..putIfAbsent('deviceId', () => deviceId);
    }
    if (nodeId != null) {
      normalizedData
        ..putIfAbsent('node_id', () => nodeId)
        ..putIfAbsent('nodeId', () => nodeId);
    }
    if (moduleId != null) {
      normalizedData
        ..putIfAbsent('module_id', () => moduleId)
        ..putIfAbsent('moduleId', () => moduleId);
    }
    if (incidentId != null) {
      normalizedData
        ..putIfAbsent('incident_id', () => incidentId)
        ..putIfAbsent('incidentId', () => incidentId);
    }
    if (ruleId != null) {
      normalizedData
        ..putIfAbsent('rule_id', () => ruleId)
        ..putIfAbsent('ruleId', () => ruleId);
    }
    if (targetRoute != null) {
      normalizedData
        ..putIfAbsent('target_route', () => targetRoute)
        ..putIfAbsent('targetRoute', () => targetRoute);
    }
    if (timestamp != null) {
      normalizedData.putIfAbsent('timestamp', () => timestamp);
    }
    if (type != null) {
      normalizedData.putIfAbsent('type', () => type);
    }

    return PushNotificationPayloadModel(
      id: id,
      title: title,
      body: body,
      severity: severity,
      userId: userId,
      flowId: flowId,
      deviceId: deviceId,
      nodeId: nodeId,
      moduleId: moduleId,
      incidentId: incidentId,
      ruleId: ruleId,
      targetRoute: targetRoute,
      timestamp: timestamp,
      type: type,
      data: normalizedData,
    );
  }

  factory PushNotificationPayloadModel.fromPayload(String payload) {
    final decoded = jsonDecode(payload);
    if (decoded is Map<String, dynamic>) {
      return PushNotificationPayloadModel.fromMap(decoded);
    }
    if (decoded is Map) {
      return PushNotificationPayloadModel.fromMap(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    throw const FormatException('Notification payload must be a JSON object.');
  }

  factory PushNotificationPayloadModel.fromEntity(PushNotification entity) {
    return PushNotificationPayloadModel(
      id: entity.id,
      title: entity.title,
      body: entity.body,
      severity: entity.severity,
      data: Map<String, dynamic>.from(entity.data),
      userId: entity.userId,
      flowId: entity.flowId,
      deviceId: entity.deviceId,
      nodeId: entity.nodeId,
      moduleId: entity.moduleId,
      incidentId: entity.incidentId,
      ruleId: entity.ruleId,
      targetRoute: entity.targetRoute,
      timestamp: entity.timestamp,
      type: entity.type,
    );
  }

  String toPayload() => jsonEncode(toMap());

  Map<String, dynamic> toMap() {
    return {
      ...data,
      'notification_id': id,
      'notificationId': id,
      'title': title,
      'body': body,
      'severity': severity.rawValue,
      if (userId != null) ...{'user_id': userId, 'userId': userId},
      if (flowId != null) ...{'flow_id': flowId, 'flowId': flowId},
      if (deviceId != null) ...{'device_id': deviceId, 'deviceId': deviceId},
      if (nodeId != null) ...{'node_id': nodeId, 'nodeId': nodeId},
      if (moduleId != null) ...{'module_id': moduleId, 'moduleId': moduleId},
      if (incidentId != null) ...{
        'incident_id': incidentId,
        'incidentId': incidentId,
      },
      if (ruleId != null) ...{'rule_id': ruleId, 'ruleId': ruleId},
      if (targetRoute != null) ...{
        'target_route': targetRoute,
        'targetRoute': targetRoute,
      },
      if (timestamp != null) 'timestamp': timestamp,
      if (type != null) 'type': type,
    };
  }

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  static String _defaultTitle(PushNotificationSeverity severity) {
    return switch (severity) {
      PushNotificationSeverity.critical => 'Critical Alert',
      PushNotificationSeverity.warning => 'Warning',
      PushNotificationSeverity.info => 'NexusFlow Update',
    };
  }
}
