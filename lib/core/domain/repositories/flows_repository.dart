import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';

abstract interface class FlowsRepository {
  Future<Either<Failure, PaginatedResult<FlowMetadata>>> getFlowsPage(
    PaginationQuery query,
  );

  Future<Either<Failure, void>> updateFlowNotificationPreference({
    required String flowId,
    required bool notificationsEnabled,
  });
}
