import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

class AlertPolicy {
  const AlertPolicy({
    required this.id,
    required this.moduleId,
    required this.readingKey,
    required this.label,
    required this.required,
    required this.thresholdRequired,
    required this.defaultEnabled,
    required this.defaultSeverity,
    required this.defaultOperator,
    required this.supportedOperators,
    required this.isActive,
    this.defaultThreshold,
    this.defaultMin,
    this.defaultMax,
  });

  final String id;
  final String moduleId;
  final String readingKey;
  final String label;
  final bool required;
  final bool thresholdRequired;
  final bool defaultEnabled;
  final PushNotificationSeverity defaultSeverity;
  final String defaultOperator;
  final num? defaultThreshold;
  final num? defaultMin;
  final num? defaultMax;
  final List<String> supportedOperators;
  final bool isActive;
}
