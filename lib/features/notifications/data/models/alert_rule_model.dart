import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/notifications/data/models/alert_rule_action_model.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';

class AlertRuleModel extends AlertRule {
  const AlertRuleModel({
    required super.id,
    required super.flowId,
    required super.nodeId,
    required super.moduleId,
    required super.readingKey,
    required super.operator,
    required super.severity,
    required super.enabled,
    required super.actions,
    super.threshold,
    super.min,
    super.max,
    super.createdAt,
    super.updatedAt,
  });

  factory AlertRuleModel.fromJson(Map<String, dynamic> json) {
    final rawActions = json['actions'] is List
        ? json['actions'] as List
        : const [];

    return AlertRuleModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      flowId: (json['flowId'] ?? '').toString(),
      nodeId: (json['nodeId'] ?? '').toString(),
      moduleId: (json['moduleId'] ?? '').toString(),
      readingKey: (json['readingKey'] ?? '').toString(),
      operator: (json['operator'] ?? '').toString(),
      threshold: _asNum(json['threshold']),
      min: _asNum(json['min']),
      max: _asNum(json['max']),
      severity: PushNotificationSeverity.fromRaw(json['severity']),
      enabled: json['enabled'] != false,
      actions: rawActions
          .map(_asStringMap)
          .where((value) => value.isNotEmpty)
          .map(AlertRuleActionModel.fromJson)
          .toList(growable: false),
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
    );
  }

  static Map<String, dynamic> requestBodyFromDraft(AlertRuleDraft draft) {
    return {
      'nodeId': draft.nodeId,
      'moduleId': draft.moduleId,
      'readingKey': draft.readingKey,
      'operator': draft.operator,
      'threshold': draft.threshold,
      'min': draft.min,
      'max': draft.max,
      'severity': draft.severity.rawValue,
      'enabled': draft.enabled,
      'actions': [
        AlertRuleActionModel.push(
          title: draft.title,
          body: draft.body,
        ).toJson(),
      ],
    };
  }

  static Map<String, dynamic> _asStringMap(Object? value) {
    if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  static num? _asNum(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '');
  }

  static DateTime? _parseDate(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text)?.toUtc();
  }
}
