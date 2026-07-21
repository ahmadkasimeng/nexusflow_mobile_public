import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';

class SubscribeModuleData {
  final IoTModulesRepository repository;

  SubscribeModuleData(this.repository);

  Stream<Either<Failure, Map<String, dynamic>>> call(
    SubscribeModuleParams params,
  ) {
    return repository.subscribeToModuleData(params.topic);
  }
}

class SubscribeModuleParams {
  final String topic;

  SubscribeModuleParams({required this.topic});
}
