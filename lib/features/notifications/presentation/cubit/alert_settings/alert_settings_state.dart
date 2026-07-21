import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/module_alert_reading.dart';

enum AlertSettingsStatus { initial, loading, loaded, failure }

class AlertSettingsState {
  const AlertSettingsState({
    required this.status,
    required this.policies,
    required this.rules,
    required this.updatingRuleIds,
    required this.deletingRuleIds,
    this.target,
    this.errorMessage,
    this.actionErrorMessage,
    this.actionErrorVersion = 0,
    this.isSubmitting = false,
  });

  const AlertSettingsState.initial()
    : this(
        status: AlertSettingsStatus.initial,
        policies: const [],
        rules: const [],
        updatingRuleIds: const {},
        deletingRuleIds: const {},
      );

  final AlertSettingsStatus status;
  final IotModuleAlertSettingsTarget? target;
  final List<AlertPolicy> policies;
  final List<AlertRule> rules;
  final Set<String> updatingRuleIds;
  final Set<String> deletingRuleIds;
  final String? errorMessage;
  final String? actionErrorMessage;
  final int actionErrorVersion;
  final bool isSubmitting;

  List<ModuleAlertReading> get supportedReadings {
    final moduleId = target?.moduleId;
    if (moduleId == null) return const <ModuleAlertReading>[];
    return ModuleAlertCapabilities.readingsForModule(moduleId);
  }

  Set<String> get usedReadingKeys =>
      rules.map((rule) => rule.readingKey).toSet();

  AlertPolicy? policyFor(String readingKey) {
    for (final policy in policies) {
      if (policy.readingKey == readingKey && policy.isActive) {
        return policy;
      }
    }
    return null;
  }

  ModuleAlertReading? readingFor(String readingKey) {
    final moduleId = target?.moduleId;
    if (moduleId == null) return null;
    return ModuleAlertCapabilities.readingFor(
      moduleId: moduleId,
      readingKey: readingKey,
    );
  }

  bool isRequired(String readingKey) => policyFor(readingKey)?.required == true;

  AlertSettingsState copyWith({
    AlertSettingsStatus? status,
    IotModuleAlertSettingsTarget? target,
    List<AlertPolicy>? policies,
    List<AlertRule>? rules,
    Set<String>? updatingRuleIds,
    Set<String>? deletingRuleIds,
    Object? errorMessage = _noChange,
    Object? actionErrorMessage = _noChange,
    int? actionErrorVersion,
    bool? isSubmitting,
  }) {
    return AlertSettingsState(
      status: status ?? this.status,
      target: target ?? this.target,
      policies: policies ?? this.policies,
      rules: rules ?? this.rules,
      updatingRuleIds: updatingRuleIds ?? this.updatingRuleIds,
      deletingRuleIds: deletingRuleIds ?? this.deletingRuleIds,
      errorMessage: identical(errorMessage, _noChange)
          ? this.errorMessage
          : errorMessage as String?,
      actionErrorMessage: identical(actionErrorMessage, _noChange)
          ? this.actionErrorMessage
          : actionErrorMessage as String?,
      actionErrorVersion: actionErrorVersion ?? this.actionErrorVersion,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

const Object _noChange = Object();
