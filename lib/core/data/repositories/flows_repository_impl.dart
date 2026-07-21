import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/data/datasources/flows_remote_data_source.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';

class FlowsRepositoryImpl implements FlowsRepository {
  final FlowsRemoteDataSource remoteDataSource;

  FlowsRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, PaginatedResult<FlowMetadata>>> getFlowsPage(
    PaginationQuery query,
  ) async {
    try {
      final result = await remoteDataSource.getFlowsPage(query);
      return Right(result);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> updateFlowNotificationPreference({
    required String flowId,
    required bool notificationsEnabled,
  }) async {
    try {
      await remoteDataSource.updateFlowNotificationPreference(
        flowId: flowId,
        notificationsEnabled: notificationsEnabled,
      );
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }
}
