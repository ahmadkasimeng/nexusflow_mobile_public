import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';

class SetModuleSkipLogic implements UseCase<void, SetModuleSkipLogicParams> {
  final IoTModulesRepository repository;

  SetModuleSkipLogic(this.repository);

  @override
  Future<Either<Failure, void>> call(SetModuleSkipLogicParams params) {
    return repository.setSkipLogic(
      flowId: params.flowId,
      nodeId: params.nodeId,
      skip: params.skip,
    );
  }
}

class SetModuleSkipLogicParams {
  final String flowId;
  final String nodeId;
  final bool skip;

  const SetModuleSkipLogicParams({
    required this.flowId,
    required this.nodeId,
    required this.skip,
  });
}
