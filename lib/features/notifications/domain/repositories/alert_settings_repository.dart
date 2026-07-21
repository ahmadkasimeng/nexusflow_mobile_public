import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';

abstract interface class AlertSettingsRepository {
  Future<Either<Failure, List<AlertPolicy>>> getPolicies({String? moduleId});

  Future<Either<Failure, List<AlertPolicy>>> upsertPolicies({
    required List<AlertPolicy> policies,
  });

  Future<Either<Failure, void>> deletePolicy({required String policyId});

  Future<Either<Failure, List<AlertRule>>> getRules({
    required String flowId,
    String? nodeId,
  });

  Future<Either<Failure, AlertRule>> createRule({
    required String flowId,
    required AlertRuleDraft draft,
  });

  Future<Either<Failure, AlertRule>> updateRule({
    required String flowId,
    required String ruleId,
    required AlertRuleDraft draft,
  });

  Future<Either<Failure, void>> deleteRule({
    required String flowId,
    required String ruleId,
  });
}
