import 'package:nexusflow_mobile/features/iot_modules/data/models/iot_module_model.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_modules_flow.dart';

class IoTModulesFlowModel {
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
  final List<IoTModuleModel> uiItems;

  const IoTModulesFlowModel({
    required this.id,
    required this.flowId,
    required this.uiItems,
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

  factory IoTModulesFlowModel.fromJson(Map<String, dynamic> json) {
    final uiItemsJson = json['uiItems'] as List<dynamic>? ?? const [];

    return IoTModulesFlowModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      flowId: (json['flowId'] ?? '').toString(),
      deviceId: json['deviceId']?.toString(),
      gpioInputTaskName: json['gpioInputTaskName']?.toString(),
      gpioOutputTaskName: json['gpioOutputTaskName']?.toString(),
      commandTopic: _nonEmptyString(json['commandTopic']),
      instantExecutionTopic: json['instantExecutionTopic']?.toString(),
      resetWifiTopic: json['resetWifiTopic']?.toString(),
      functionErrorTopicPattern: json['functionErrorTopicPattern']?.toString(),
      logicDebugTopic: json['logicDebugTopic']?.toString(),
      deviceOnlineStatusTopic: json['deviceOnlineStatusTopic']?.toString(),
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
      version: _asInt(json['__v']),
      uiItems: uiItemsJson
          .whereType<Map<String, dynamic>>()
          .map(IoTModuleModel.fromJson)
          .toList(),
    );
  }

  IoTModulesFlow toEntity() {
    return IoTModulesFlow(
      id: id,
      flowId: flowId,
      deviceId: deviceId,
      gpioInputTaskName: gpioInputTaskName,
      gpioOutputTaskName: gpioOutputTaskName,
      commandTopic: commandTopic,
      instantExecutionTopic: instantExecutionTopic,
      resetWifiTopic: resetWifiTopic,
      functionErrorTopicPattern: functionErrorTopicPattern,
      logicDebugTopic: logicDebugTopic,
      deviceOnlineStatusTopic: deviceOnlineStatusTopic,
      createdAt: createdAt,
      updatedAt: updatedAt,
      version: version,
      modules: uiItems
          .map((item) => item.toEntity(commandTopic: commandTopic))
          .toList(),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static String? _nonEmptyString(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }
}
