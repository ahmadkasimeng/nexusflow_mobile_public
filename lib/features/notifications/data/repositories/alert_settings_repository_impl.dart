import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/features/notifications/data/datasources/alert_settings_remote_data_source.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/alert_settings_repository.dart';

class AlertSettingsRepositoryImpl implements AlertSettingsRepository {
  const AlertSettingsRepositoryImpl(this.remoteDataSource);

  final AlertSettingsRemoteDataSource remoteDataSource;

  @override
  Future<Either<Failure, List<AlertPolicy>>> getPolicies({
    String? moduleId,
  }) async {
    try {
      final policies = await remoteDataSource.getPolicies(moduleId: moduleId);
      return Right(policies);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to fetch alert policies', stackTrace));
    }
  }

  @override
  Future<Either<Failure, List<AlertPolicy>>> upsertPolicies({
    required List<AlertPolicy> policies,
  }) async {
    try {
      final result = await remoteDataSource.upsertPolicies(policies: policies);
      return Right(result);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to save alert policies', stackTrace));
    }
  }

  @override
  Future<Either<Failure, void>> deletePolicy({required String policyId}) async {
    try {
      await remoteDataSource.deletePolicy(policyId: policyId);
      return const Right(null);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to delete alert policy', stackTrace));
    }
  }

  @override
  Future<Either<Failure, List<AlertRule>>> getRules({
    required String flowId,
    String? nodeId,
  }) async {
    try {
      final rules = await remoteDataSource.getRules(
        flowId: flowId,
        nodeId: nodeId,
      );
      return Right(rules);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to fetch alert rules', stackTrace));
    }
  }

  @override
  Future<Either<Failure, AlertRule>> createRule({
    required String flowId,
    required AlertRuleDraft draft,
  }) async {
    try {
      final rule = await remoteDataSource.createRule(
        flowId: flowId,
        draft: draft,
      );
      return Right(rule);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to create alert rule', stackTrace));
    }
  }

  @override
  Future<Either<Failure, AlertRule>> updateRule({
    required String flowId,
    required String ruleId,
    required AlertRuleDraft draft,
  }) async {
    try {
      final rule = await remoteDataSource.updateRule(
        flowId: flowId,
        ruleId: ruleId,
        draft: draft,
      );
      return Right(rule);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to update alert rule', stackTrace));
    }
  }

  @override
  Future<Either<Failure, void>> deleteRule({
    required String flowId,
    required String ruleId,
  }) async {
    try {
      await remoteDataSource.deleteRule(flowId: flowId, ruleId: ruleId);
      return const Right(null);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    } catch (error, stackTrace) {
      return Left(Failure('Failed to delete alert rule', stackTrace));
    }
  }
}
