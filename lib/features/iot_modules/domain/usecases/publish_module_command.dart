import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';

class PublishModuleCommand implements UseCase<void, PublishCommandParams> {
  final IoTModulesRepository repository;

  PublishModuleCommand(this.repository);

  @override
  Future<Either<Failure, void>> call(PublishCommandParams params) async {
    return repository.publishCommand(params.topic, params.payload);
  }
}

class PublishCommandParams {
  final String topic;
  final Map<String, dynamic> payload;

  PublishCommandParams({required this.topic, required this.payload});
}
