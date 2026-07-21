import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/alert_settings_usecases.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_settings/alert_settings_state.dart';

class AlertSettingsCubit extends Cubit<AlertSettingsState> {
  AlertSettingsCubit({
    required GetAlertPolicies getAlertPolicies,
    required GetAlertRules getAlertRules,
    required CreateAlertRule createAlertRule,
    required UpdateAlertRule updateAlertRule,
    required DeleteAlertRule deleteAlertRule,
  }) : _getAlertPolicies = getAlertPolicies,
       _getAlertRules = getAlertRules,
       _createAlertRule = createAlertRule,
       _updateAlertRule = updateAlertRule,
       _deleteAlertRule = deleteAlertRule,
       super(const AlertSettingsState.initial());

  final GetAlertPolicies _getAlertPolicies;
  final GetAlertRules _getAlertRules;
  final CreateAlertRule _createAlertRule;
  final UpdateAlertRule _updateAlertRule;
  final DeleteAlertRule _deleteAlertRule;

  Future<void> load(IotModuleAlertSettingsTarget target) async {
    emit(
      state.copyWith(
        status: AlertSettingsStatus.loading,
        target: target,
        policies: const [],
        rules: const [],
        errorMessage: null,
        actionErrorMessage: null,
      ),
    );

    final policiesResult = await _getAlertPolicies(
      GetAlertPoliciesParams(moduleId: target.moduleId),
    );

    if (isClosed) return;

    final policies = policiesResult.fold((failure) {
      emit(
        state.copyWith(
          status: AlertSettingsStatus.failure,
          errorMessage: failure.message,
        ),
      );
      return null;
    }, (policies) => policies);
    if (policies == null) return;

    final rulesResult = await _getAlertRules(
      GetAlertRulesParams(flowId: target.flowId, nodeId: target.nodeId),
    );

    if (isClosed) return;

    rulesResult.fold(
      (failure) => emit(
        state.copyWith(
          status: AlertSettingsStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (rules) => emit(
        state.copyWith(
          status: AlertSettingsStatus.loaded,
          policies: policies,
          rules: _sortRules(rules),
          errorMessage: null,
        ),
      ),
    );
  }

  Future<bool> createRule(AlertRuleDraft draft) async {
    final target = state.target;
    if (target == null || state.isSubmitting) return false;

    emit(state.copyWith(isSubmitting: true, actionErrorMessage: null));

    final result = await _createAlertRule(
      CreateAlertRuleParams(flowId: target.flowId, draft: draft),
    );

    if (isClosed) return false;

    return result.fold(
      (failure) {
        emitActionError(failure.message, isSubmitting: false);
        return false;
      },
      (rule) {
        emit(
          state.copyWith(
            rules: _sortRules([...state.rules, rule]),
            isSubmitting: false,
            actionErrorMessage: null,
          ),
        );
        return true;
      },
    );
  }

  Future<bool> updateRule({
    required String ruleId,
    required AlertRuleDraft draft,
  }) async {
    final target = state.target;
    if (target == null || state.isSubmitting) return false;

    emit(state.copyWith(isSubmitting: true, actionErrorMessage: null));

    final result = await _updateAlertRule(
      UpdateAlertRuleParams(
        flowId: target.flowId,
        ruleId: ruleId,
        draft: draft,
      ),
    );

    if (isClosed) return false;

    return result.fold(
      (failure) {
        emitActionError(failure.message, isSubmitting: false);
        return false;
      },
      (rule) {
        emit(
          state.copyWith(
            rules: _replaceRule(state.rules, rule),
            isSubmitting: false,
            actionErrorMessage: null,
          ),
        );
        return true;
      },
    );
  }

  Future<void> setRuleEnabled(AlertRule rule, bool enabled) async {
    final target = state.target;
    if (target == null || state.updatingRuleIds.contains(rule.id)) return;

    if (!enabled && state.isRequired(rule.readingKey)) {
      emitActionError('This alert rule is required and cannot be disabled.');
      return;
    }

    emit(
      state.copyWith(
        updatingRuleIds: {...state.updatingRuleIds, rule.id},
        actionErrorMessage: null,
      ),
    );

    final result = await _updateAlertRule(
      UpdateAlertRuleParams(
        flowId: target.flowId,
        ruleId: rule.id,
        draft: AlertRuleDraft.fromRule(rule, enabled: enabled),
      ),
    );

    if (isClosed) return;

    result.fold(
      (failure) => emit(
        state.copyWith(
          updatingRuleIds: _without(state.updatingRuleIds, rule.id),
          actionErrorMessage: failure.message,
          actionErrorVersion: state.actionErrorVersion + 1,
        ),
      ),
      (updatedRule) => emit(
        state.copyWith(
          rules: _replaceRule(state.rules, updatedRule),
          updatingRuleIds: _without(state.updatingRuleIds, rule.id),
          actionErrorMessage: null,
        ),
      ),
    );
  }

  Future<bool> deleteRule(AlertRule rule) async {
    final target = state.target;
    if (target == null || state.deletingRuleIds.contains(rule.id)) {
      return false;
    }

    if (state.isRequired(rule.readingKey)) {
      emitActionError('This alert rule is required and cannot be deleted.');
      return false;
    }

    emit(
      state.copyWith(
        deletingRuleIds: {...state.deletingRuleIds, rule.id},
        actionErrorMessage: null,
      ),
    );

    final result = await _deleteAlertRule(
      DeleteAlertRuleParams(flowId: target.flowId, ruleId: rule.id),
    );

    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            deletingRuleIds: _without(state.deletingRuleIds, rule.id),
            actionErrorMessage: failure.message,
            actionErrorVersion: state.actionErrorVersion + 1,
          ),
        );
        return false;
      },
      (_) {
        emit(
          state.copyWith(
            rules: state.rules
                .where((candidate) => candidate.id != rule.id)
                .toList(growable: false),
            deletingRuleIds: _without(state.deletingRuleIds, rule.id),
            actionErrorMessage: null,
          ),
        );
        return true;
      },
    );
  }

  void clearActionError() {
    if (state.actionErrorMessage == null) return;
    emit(state.copyWith(actionErrorMessage: null));
  }

  void emitActionError(String message, {bool? isSubmitting}) {
    emit(
      state.copyWith(
        actionErrorMessage: message,
        actionErrorVersion: state.actionErrorVersion + 1,
        isSubmitting: isSubmitting,
      ),
    );
  }

  List<AlertRule> _replaceRule(List<AlertRule> rules, AlertRule replacement) {
    return _sortRules(
      rules
          .map((rule) => rule.id == replacement.id ? replacement : rule)
          .toList(growable: false),
    );
  }

  List<AlertRule> _sortRules(List<AlertRule> rules) {
    final readings = state.supportedReadings;
    int orderOf(AlertRule rule) {
      final index = readings.indexWhere(
        (reading) => reading.readingKey == rule.readingKey,
      );
      return index == -1 ? 999 : index;
    }

    final sorted = [...rules]
      ..sort((left, right) {
        final order = orderOf(left).compareTo(orderOf(right));
        if (order != 0) return order;
        return left.readingKey.compareTo(right.readingKey);
      });
    return sorted;
  }

  Set<String> _without(Set<String> values, String value) {
    return {...values}..remove(value);
  }
}
