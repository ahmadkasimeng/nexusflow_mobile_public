import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy_draft.dart';

class AlertPolicyModel extends AlertPolicy {
  const AlertPolicyModel({
    required super.id,
    required super.moduleId,
    required super.readingKey,
    required super.label,
    required super.required,
    required super.thresholdRequired,
    required super.defaultEnabled,
    required super.defaultSeverity,
    required super.defaultOperator,
    required super.supportedOperators,
    required super.isActive,
    super.defaultThreshold,
    super.defaultMin,
    super.defaultMax,
  });

  factory AlertPolicyModel.fromJson(Map<String, dynamic> json) {
    final supportedOperators = json['supportedOperators'] is List
        ? (json['supportedOperators'] as List)
              .map((value) => value.toString())
              .where((value) => value.trim().isNotEmpty)
              .toList(growable: false)
        : const <String>[];

    return AlertPolicyModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      moduleId: (json['moduleId'] ?? '').toString(),
      readingKey: (json['readingKey'] ?? '').toString(),
      label: (json['label'] ?? json['readingKey'] ?? '').toString(),
      required: json['required'] == true,
      thresholdRequired: json['thresholdRequired'] != false,
      defaultEnabled: json['defaultEnabled'] != false,
      defaultSeverity: PushNotificationSeverity.fromRaw(
        json['defaultSeverity'],
      ),
      defaultOperator:
          (json['defaultOperator'] ??
                  (supportedOperators.isEmpty ? '>' : supportedOperators.first))
              .toString(),
      defaultThreshold: _asNum(json['defaultThreshold']),
      defaultMin: _asNum(json['defaultMin']),
      defaultMax: _asNum(json['defaultMax']),
      supportedOperators: supportedOperators,
      isActive: json['isActive'] != false,
    );
  }

  static Map<String, dynamic> requestBodyFromDraft(AlertPolicyDraft draft) {
    return {
      'moduleId': draft.moduleId.trim(),
      'readingKey': draft.readingKey.trim(),
      'label': draft.label.trim(),
      'required': draft.required,
      'thresholdRequired': draft.thresholdRequired,
      'defaultEnabled': draft.defaultEnabled,
      'defaultSeverity': draft.defaultSeverity.rawValue,
      'defaultOperator': draft.defaultOperator,
      'defaultThreshold': draft.defaultThreshold,
      'defaultMin': draft.defaultMin,
      'defaultMax': draft.defaultMax,
      'supportedOperators': draft.supportedOperators,
      'isActive': draft.isActive,
    };
  }

  static Map<String, dynamic> requestBodyFromPolicy(AlertPolicy policy) {
    return requestBodyFromDraft(
      AlertPolicyDraft(
        moduleId: policy.moduleId,
        readingKey: policy.readingKey,
        label: policy.label,
        required: policy.required,
        thresholdRequired: policy.thresholdRequired,
        defaultEnabled: policy.defaultEnabled,
        defaultSeverity: policy.defaultSeverity,
        defaultOperator: policy.defaultOperator,
        defaultThreshold: policy.defaultThreshold,
        defaultMin: policy.defaultMin,
        defaultMax: policy.defaultMax,
        supportedOperators: policy.supportedOperators,
        isActive: policy.isActive,
      ),
    );
  }

  static num? _asNum(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '');
  }
}
