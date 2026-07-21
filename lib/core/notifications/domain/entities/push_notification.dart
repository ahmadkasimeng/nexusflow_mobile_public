import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

class PushNotification {
  const PushNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.severity,
    required this.data,
    this.userId,
    this.flowId,
    this.deviceId,
    this.nodeId,
    this.moduleId,
    this.incidentId,
    this.ruleId,
    this.targetRoute,
    this.timestamp,
    this.type,
  });

  final String id;
  final String title;
  final String body;
  final PushNotificationSeverity severity;
  final String? userId;
  final String? flowId;
  final String? deviceId;
  final String? nodeId;
  final String? moduleId;
  final String? incidentId;
  final String? ruleId;
  final String? targetRoute;
  final String? timestamp;
  final String? type;
  final Map<String, dynamic> data;

  bool get hasFlowTarget => flowId != null && flowId!.trim().isNotEmpty;
  bool get hasUserTarget => userId != null && userId!.trim().isNotEmpty;
}
