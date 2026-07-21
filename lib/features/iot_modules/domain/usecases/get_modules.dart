import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';

/// Fetches all IoT modules for a given flow from the repository.
class GetModules extends UseCase<List<IoTModule>, GetModulesParams> {
  final IoTModulesRepository repository;

  GetModules(this.repository);

  @override
  Future<Either<Failure, List<IoTModule>>> call(GetModulesParams params) {
    return repository.getModules(params.flowId);
  }
}

class GetModulesParams {
  final String flowId;
  const GetModulesParams({required this.flowId});
}
