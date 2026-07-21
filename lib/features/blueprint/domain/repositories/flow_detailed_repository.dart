import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';

abstract interface class FlowDetailedRepository {
  Future<Either<Failure, FlowDetailed>> getFlowDetailed(String flowId);
}
