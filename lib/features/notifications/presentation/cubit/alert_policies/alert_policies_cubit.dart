import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/alert_settings_usecases.dart';

import 'alert_policies_state.dart';

class AlertPoliciesCubit extends Cubit<AlertPoliciesState> {
  AlertPoliciesCubit({
    required GetAlertPolicies getAlertPolicies,
    required UpsertAlertPolicies upsertAlertPolicies,
    required DeleteAlertPolicy deleteAlertPolicy,
  }) : _getAlertPolicies = getAlertPolicies,
       _upsertAlertPolicies = upsertAlertPolicies,
       _deleteAlertPolicy = deleteAlertPolicy,
       super(const AlertPoliciesState.initial());

  final GetAlertPolicies _getAlertPolicies;
  final UpsertAlertPolicies _upsertAlertPolicies;
  final DeleteAlertPolicy _deleteAlertPolicy;

  Future<void> load({String? moduleId}) async {
    final normalizedModuleId = _normalizeOptional(moduleId);
    emit(
      state.copyWith(
        status: AlertPoliciesStatus.loading,
        moduleFilter: normalizedModuleId,
        errorMessage: null,
        actionErrorMessage: null,
      ),
    );

    final result = await _getAlertPolicies(
      GetAlertPoliciesParams(moduleId: normalizedModuleId),
    );

    if (isClosed) return;

    result.fold(
      (failure) {
        AppLogger.e('Failed to load alert policies');
        emit(
          state.copyWith(
            status: AlertPoliciesStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (policies) => emit(
        state.copyWith(
          status: AlertPoliciesStatus.loaded,
          policies: _sortPolicies(policies),
          errorMessage: null,
        ),
      ),
    );
  }

  void setSearchQuery(String value) {
    emit(state.copyWith(searchQuery: value));
  }

  Future<bool> createPolicy(AlertPolicyDraft draft) async {
    final duplicate = state.policies.any(
      (policy) =>
          policy.moduleId == draft.moduleId &&
          policy.readingKey == draft.readingKey,
    );
    if (duplicate) {
      emit(
        state.copyWith(
          actionErrorMessage:
              'A policy already exists for ${draft.moduleId} / ${draft.readingKey}.',
        ),
      );
      return false;
    }

    return _savePolicies([
      ...state.policies,
      _policyFromDraft(draft: draft, id: ''),
    ]);
  }

  Future<bool> updatePolicy({
    required String policyId,
    required AlertPolicyDraft draft,
  }) {
    final next = state.policies
        .map((policy) {
          if (policy.id != policyId) return policy;
          return _policyFromDraft(draft: draft, id: policyId);
        })
        .toList(growable: false);
    return _savePolicies(next);
  }

  Future<bool> deletePolicy(AlertPolicy policy) async {
    if (state.deletingPolicyIds.contains(policy.id)) return false;

    emit(
      state.copyWith(
        deletingPolicyIds: {...state.deletingPolicyIds, policy.id},
        actionErrorMessage: null,
      ),
    );

    final result = await _deleteAlertPolicy(
      DeleteAlertPolicyParams(policyId: policy.id),
    );

    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            deletingPolicyIds: _without(state.deletingPolicyIds, policy.id),
            actionErrorMessage: failure.message,
          ),
        );
        return false;
      },
      (_) {
        emit(
          state.copyWith(
            policies: state.policies
                .where((candidate) => candidate.id != policy.id)
                .toList(growable: false),
            deletingPolicyIds: _without(state.deletingPolicyIds, policy.id),
            actionErrorMessage: null,
          ),
        );
        return true;
      },
    );
  }

  Future<bool> _savePolicies(List<AlertPolicy> policies) async {
    if (state.isSubmitting) return false;

    emit(state.copyWith(isSubmitting: true, actionErrorMessage: null));

    final result = await _upsertAlertPolicies(
      UpsertAlertPoliciesParams(policies: policies),
    );

    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            isSubmitting: false,
            actionErrorMessage: failure.message,
          ),
        );
        return false;
      },
      (_) {
        emit(state.copyWith(isSubmitting: false, actionErrorMessage: null));
        load(moduleId: state.moduleFilter);
        return true;
      },
    );
  }

  AlertPolicy _policyFromDraft({
    required AlertPolicyDraft draft,
    required String id,
  }) {
    return AlertPolicy(
      id: id,
      moduleId: draft.moduleId,
      readingKey: draft.readingKey,
      label: draft.label,
      required: draft.required,
      thresholdRequired: draft.thresholdRequired,
      defaultEnabled: draft.defaultEnabled,
      defaultSeverity: draft.defaultSeverity,
      defaultOperator: draft.defaultOperator,
      defaultThreshold: draft.defaultThreshold,
      defaultMin: draft.defaultMin,
      defaultMax: draft.defaultMax,
      supportedOperators: draft.supportedOperators,
      isActive: draft.isActive,
    );
  }

  List<AlertPolicy> _sortPolicies(List<AlertPolicy> policies) {
    return [...policies]..sort((left, right) {
      final moduleOrder = left.moduleId.compareTo(right.moduleId);
      if (moduleOrder != 0) return moduleOrder;
      return left.readingKey.compareTo(right.readingKey);
    });
  }

  Set<String> _without(Set<String> values, String value) {
    return {...values}..remove(value);
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}

AlertPolicyDraft draftFromPolicy(AlertPolicy policy) {
  return AlertPolicyDraft(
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
  );
}

AlertPolicyDraft emptyAlertPolicyDraft() {
  return const AlertPolicyDraft(
    moduleId: '',
    readingKey: '',
    label: '',
    required: false,
    thresholdRequired: false,
    defaultEnabled: true,
    defaultSeverity: PushNotificationSeverity.warning,
    defaultOperator: '>',
    defaultThreshold: null,
    defaultMin: null,
    defaultMax: null,
    supportedOperators: ['>', '<', '>=', '<='],
    isActive: true,
  );
}
