import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';

class IoTModulesFlow {
  final String id;
  final String flowId;
  final String? deviceId;
  final String? gpioInputTaskName;
  final String? gpioOutputTaskName;
  final String? commandTopic;
  final String? instantExecutionTopic;
  final String? resetWifiTopic;
  final String? functionErrorTopicPattern;
  final String? logicDebugTopic;
  final String? deviceOnlineStatusTopic;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? version;
  final List<IoTModule> modules;

  const IoTModulesFlow({
    required this.id,
    required this.flowId,
    required this.modules,
    this.deviceId,
    this.gpioInputTaskName,
    this.gpioOutputTaskName,
    this.commandTopic,
    this.instantExecutionTopic,
    this.resetWifiTopic,
    this.functionErrorTopicPattern,
    this.logicDebugTopic,
    this.deviceOnlineStatusTopic,
    this.createdAt,
    this.updatedAt,
    this.version,
  });
}
