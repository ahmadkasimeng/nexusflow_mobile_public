import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/blueprint/data/datasources/flow_detailed_remote_data_source.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/repositories/flow_detailed_repository.dart';

class FlowDetailedRepositoryImpl implements FlowDetailedRepository {
  final FlowDetailedRemoteDataSource remoteDataSource;

  FlowDetailedRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, FlowDetailed>> getFlowDetailed(String flowId) async {
    try {
      final detailed = await remoteDataSource.getFlowDetailed(flowId);
      return Right(detailed);
    } on ServerException catch (e, s) {
      AppLogger.e('Flow details repository request failed', stackTrace: s);
      return Left(Failure(e.message));
    } catch (_, s) {
      AppLogger.e(
        'Flow details repository request failed unexpectedly',
        stackTrace: s,
      );
      return Left(Failure('Failed to fetch flow details'));
    }
  }
}
