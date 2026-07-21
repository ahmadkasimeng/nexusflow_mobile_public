import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/features/iot_modules/data/datasources/iot_modules_remote_data_source.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_modules_flow.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';

class IoTModulesRepositoryImpl implements IoTModulesRepository {
  final DashboardRemoteDataSource remoteDataSource;

  IoTModulesRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, List<IoTModule>>> getModules(String flowId) async {
    final result = await getModulesFlow(flowId);
    return result.map((flow) => flow.modules);
  }

  @override
  Future<Either<Failure, IoTModulesFlow>> getModulesFlow(String flowId) async {
    try {
      final flow = await remoteDataSource.getModulesFlow(flowId);
      return Right(flow.toEntity());
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Stream<Either<Failure, Map<String, dynamic>>> subscribeToModuleData(
    String topic,
  ) async* {
    try {
      await for (final message in remoteDataSource.subscribeToModuleData(
        topic,
      )) {
        yield Right(message);
      }
    } on ServerException catch (e) {
      yield Left(Failure(e.message));
    } catch (e) {
      yield Left(Failure('An unexpected error occurred: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, void>> publishCommand(
    String topic,
    Map<String, dynamic> payload,
  ) async {
    try {
      await remoteDataSource.publishCommand(topic, payload);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    } catch (e) {
      return Left(Failure('Failed to publish command: ${e.toString()}'));
    }
  }

  @override
  Future<Either<Failure, void>> setSkipLogic({
    required String flowId,
    required String nodeId,
    required bool skip,
  }) async {
    try {
      await remoteDataSource.setSkipLogic(
        flowId: flowId,
        nodeId: nodeId,
        skip: skip,
      );
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    } catch (e) {
      return Left(Failure('Failed to update control mode: ${e.toString()}'));
    }
  }
}
