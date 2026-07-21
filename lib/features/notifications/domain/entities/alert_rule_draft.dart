import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';

class AlertRuleDraft {
  const AlertRuleDraft({
    required this.nodeId,
    required this.moduleId,
    required this.readingKey,
    required this.operator,
    required this.severity,
    required this.enabled,
    required this.title,
    required this.body,
    this.threshold,
    this.min,
    this.max,
  });

  factory AlertRuleDraft.fromRule(AlertRule rule, {bool? enabled}) {
    return AlertRuleDraft(
      nodeId: rule.nodeId,
      moduleId: rule.moduleId,
      readingKey: rule.readingKey,
      operator: rule.operator,
      threshold: rule.threshold,
      min: rule.min,
      max: rule.max,
      severity: rule.severity,
      enabled: enabled ?? rule.enabled,
      title: rule.title,
      body: rule.body,
    );
  }

  final String nodeId;
  final String moduleId;
  final String readingKey;
  final String operator;
  final num? threshold;
  final num? min;
  final num? max;
  final PushNotificationSeverity severity;
  final bool enabled;
  final String title;
  final String body;
}
