import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_modules_flow.dart';

abstract interface class IoTModulesRepository {
  /// Fetches the flow-level module configuration for a given flow.
  Future<Either<Failure, IoTModulesFlow>> getModulesFlow(String flowId);

  /// Fetches the list of IoT modules for a given flow.
  Future<Either<Failure, List<IoTModule>>> getModules(String flowId);

  /// Subscribes to a specific module topic and yields incoming data.
  Stream<Either<Failure, Map<String, dynamic>>> subscribeToModuleData(
    String topic,
  );

  /// Publishes a command to the specified topic.
  Future<Either<Failure, void>> publishCommand(
    String topic,
    Map<String, dynamic> payload,
  );

  /// Toggles skip-logic for a connected GPIO output node.
  Future<Either<Failure, void>> setSkipLogic({
    required String flowId,
    required String nodeId,
    required bool skip,
  });
}
