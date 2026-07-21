import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_action.dart';

class AlertRuleActionModel extends AlertRuleAction {
  const AlertRuleActionModel({required super.type, required super.payload});

  factory AlertRuleActionModel.fromJson(Map<String, dynamic> json) {
    return AlertRuleActionModel(
      type: (json['type'] ?? '').toString(),
      payload: _asStringMap(json['payload']),
    );
  }

  factory AlertRuleActionModel.push({
    required String title,
    required String body,
  }) {
    return AlertRuleActionModel(
      type: 'send_push',
      payload: {'title': title, 'body': body},
    );
  }

  Map<String, dynamic> toJson() => {'type': type, 'payload': payload};

  static Map<String, dynamic> _asStringMap(Object? value) {
    if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }
}
