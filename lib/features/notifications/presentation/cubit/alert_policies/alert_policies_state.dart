import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';

enum AlertPoliciesStatus { initial, loading, loaded, failure }

class AlertPoliciesState {
  const AlertPoliciesState({
    required this.status,
    required this.policies,
    required this.moduleFilter,
    required this.searchQuery,
    required this.isSubmitting,
    required this.deletingPolicyIds,
    this.errorMessage,
    this.actionErrorMessage,
  });

  const AlertPoliciesState.initial()
    : status = AlertPoliciesStatus.initial,
      policies = const [],
      moduleFilter = null,
      searchQuery = '',
      isSubmitting = false,
      deletingPolicyIds = const {},
      errorMessage = null,
      actionErrorMessage = null;

  final AlertPoliciesStatus status;
  final List<AlertPolicy> policies;
  final String? moduleFilter;
  final String searchQuery;
  final bool isSubmitting;
  final Set<String> deletingPolicyIds;
  final String? errorMessage;
  final String? actionErrorMessage;

  List<AlertPolicy> get filteredPolicies {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) return policies;

    return policies
        .where((policy) {
          return policy.label.toLowerCase().contains(query) ||
              policy.moduleId.toLowerCase().contains(query) ||
              policy.readingKey.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  AlertPoliciesState copyWith({
    AlertPoliciesStatus? status,
    List<AlertPolicy>? policies,
    Object? moduleFilter = _noChange,
    String? searchQuery,
    bool? isSubmitting,
    Set<String>? deletingPolicyIds,
    Object? errorMessage = _noChange,
    Object? actionErrorMessage = _noChange,
  }) {
    return AlertPoliciesState(
      status: status ?? this.status,
      policies: policies ?? this.policies,
      moduleFilter: identical(moduleFilter, _noChange)
          ? this.moduleFilter
          : moduleFilter as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      deletingPolicyIds: deletingPolicyIds ?? this.deletingPolicyIds,
      errorMessage: identical(errorMessage, _noChange)
          ? this.errorMessage
          : errorMessage as String?,
      actionErrorMessage: identical(actionErrorMessage, _noChange)
          ? this.actionErrorMessage
          : actionErrorMessage as String?,
    );
  }
}

const Object _noChange = Object();
