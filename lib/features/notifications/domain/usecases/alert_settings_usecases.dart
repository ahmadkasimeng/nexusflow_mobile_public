import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/alert_settings_repository.dart';

class GetAlertPolicies
    implements UseCase<List<AlertPolicy>, GetAlertPoliciesParams> {
  const GetAlertPolicies(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, List<AlertPolicy>>> call(
    GetAlertPoliciesParams params,
  ) {
    return repository.getPolicies(moduleId: params.moduleId);
  }
}

class UpsertAlertPolicies
    implements UseCase<List<AlertPolicy>, UpsertAlertPoliciesParams> {
  const UpsertAlertPolicies(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, List<AlertPolicy>>> call(
    UpsertAlertPoliciesParams params,
  ) {
    return repository.upsertPolicies(policies: params.policies);
  }
}

class DeleteAlertPolicy implements UseCase<void, DeleteAlertPolicyParams> {
  const DeleteAlertPolicy(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, void>> call(DeleteAlertPolicyParams params) {
    return repository.deletePolicy(policyId: params.policyId);
  }
}

class GetAlertRules implements UseCase<List<AlertRule>, GetAlertRulesParams> {
  const GetAlertRules(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, List<AlertRule>>> call(GetAlertRulesParams params) {
    return repository.getRules(flowId: params.flowId, nodeId: params.nodeId);
  }
}

class UpsertAlertPoliciesParams extends Equatable {
  const UpsertAlertPoliciesParams({required this.policies});

  final List<AlertPolicy> policies;

  @override
  List<Object?> get props => [policies];
}

class DeleteAlertPolicyParams extends Equatable {
  const DeleteAlertPolicyParams({required this.policyId});

  final String policyId;

  @override
  List<Object?> get props => [policyId];
}

class CreateAlertRule implements UseCase<AlertRule, CreateAlertRuleParams> {
  const CreateAlertRule(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, AlertRule>> call(CreateAlertRuleParams params) {
    return repository.createRule(flowId: params.flowId, draft: params.draft);
  }
}

class UpdateAlertRule implements UseCase<AlertRule, UpdateAlertRuleParams> {
  const UpdateAlertRule(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, AlertRule>> call(UpdateAlertRuleParams params) {
    return repository.updateRule(
      flowId: params.flowId,
      ruleId: params.ruleId,
      draft: params.draft,
    );
  }
}

class DeleteAlertRule implements UseCase<void, DeleteAlertRuleParams> {
  const DeleteAlertRule(this.repository);

  final AlertSettingsRepository repository;

  @override
  Future<Either<Failure, void>> call(DeleteAlertRuleParams params) {
    return repository.deleteRule(flowId: params.flowId, ruleId: params.ruleId);
  }
}

class GetAlertPoliciesParams extends Equatable {
  const GetAlertPoliciesParams({this.moduleId});

  final String? moduleId;

  @override
  List<Object?> get props => [moduleId];
}

class GetAlertRulesParams extends Equatable {
  const GetAlertRulesParams({required this.flowId, this.nodeId});

  final String flowId;
  final String? nodeId;

  @override
  List<Object?> get props => [flowId, nodeId];
}

class CreateAlertRuleParams extends Equatable {
  const CreateAlertRuleParams({required this.flowId, required this.draft});

  final String flowId;
  final AlertRuleDraft draft;

  @override
  List<Object?> get props => [flowId, draft];
}

class UpdateAlertRuleParams extends Equatable {
  const UpdateAlertRuleParams({
    required this.flowId,
    required this.ruleId,
    required this.draft,
  });

  final String flowId;
  final String ruleId;
  final AlertRuleDraft draft;

  @override
  List<Object?> get props => [flowId, ruleId, draft];
}

class DeleteAlertRuleParams extends Equatable {
  const DeleteAlertRuleParams({required this.flowId, required this.ruleId});

  final String flowId;
  final String ruleId;

  @override
  List<Object?> get props => [flowId, ruleId];
}
