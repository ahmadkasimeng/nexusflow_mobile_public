import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/repositories/flow_detailed_repository.dart';

class GetFlowDetailed extends UseCase<FlowDetailed, GetFlowDetailedParams> {
  final FlowDetailedRepository repository;

  GetFlowDetailed(this.repository);

  @override
  Future<Either<Failure, FlowDetailed>> call(GetFlowDetailedParams params) {
    if (params.flowId.trim().isEmpty) {
      return Future.value(
        Left(
          Failure(
            'Flow id is missing. Cannot fetch detailed flow without a valid id.',
          ),
        ),
      );
    }

    return repository.getFlowDetailed(params.flowId.trim());
  }
}

class GetFlowDetailedParams {
  final String flowId;

  const GetFlowDetailedParams({required this.flowId});
}
