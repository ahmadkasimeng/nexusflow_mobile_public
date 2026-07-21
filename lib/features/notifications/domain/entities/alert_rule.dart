import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_action.dart';

class AlertRule {
  const AlertRule({
    required this.id,
    required this.flowId,
    required this.nodeId,
    required this.moduleId,
    required this.readingKey,
    required this.operator,
    required this.severity,
    required this.enabled,
    required this.actions,
    this.threshold,
    this.min,
    this.max,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String flowId;
  final String nodeId;
  final String moduleId;
  final String readingKey;
  final String operator;
  final num? threshold;
  final num? min;
  final num? max;
  final PushNotificationSeverity severity;
  final bool enabled;
  final List<AlertRuleAction> actions;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AlertRuleAction? get pushAction {
    for (final action in actions) {
      if (action.type == 'send_push') return action;
    }
    return actions.isEmpty ? null : actions.first;
  }

  String get title => pushAction?.title ?? 'Alert';
  String get body => pushAction?.body ?? 'Alert condition met';

  AlertRule copyWith({
    String? id,
    String? flowId,
    String? nodeId,
    String? moduleId,
    String? readingKey,
    String? operator,
    Object? threshold = _noChange,
    Object? min = _noChange,
    Object? max = _noChange,
    PushNotificationSeverity? severity,
    bool? enabled,
    List<AlertRuleAction>? actions,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AlertRule(
      id: id ?? this.id,
      flowId: flowId ?? this.flowId,
      nodeId: nodeId ?? this.nodeId,
      moduleId: moduleId ?? this.moduleId,
      readingKey: readingKey ?? this.readingKey,
      operator: operator ?? this.operator,
      threshold: identical(threshold, _noChange)
          ? this.threshold
          : threshold as num?,
      min: identical(min, _noChange) ? this.min : min as num?,
      max: identical(max, _noChange) ? this.max : max as num?,
      severity: severity ?? this.severity,
      enabled: enabled ?? this.enabled,
      actions: actions ?? this.actions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const Object _noChange = Object();
