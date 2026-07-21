import 'package:nexusflow_mobile/core/data/models/mappers/iot_entity_mapper.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';

/// Data model for a single UI item from GET /ui/flow/{flowId} response.
class IoTModuleModel {
  final String moduleId;
  final String? nodeId;
  final String moduleName;
  final String? topic;
  final String? responseTopic;
  final String? channel;
  final String? alias;
  final int? pin;
  final int? digitalPin;
  final int? analogPin;
  final int? triggerPin;
  final int? echoPin;
  final bool? isFloating;
  final bool? isConnected;
  final bool? isDigital;
  final bool? isAnalog;

  /// Explicit module type from the API: "input" or "output".
  final String? apiModuleType;

  const IoTModuleModel({
    required this.moduleId,
    this.nodeId,
    required this.moduleName,
    this.topic,
    this.responseTopic,
    this.channel,
    this.alias,
    this.pin,
    this.digitalPin,
    this.analogPin,
    this.triggerPin,
    this.echoPin,
    this.isFloating,
    this.isConnected,
    this.isDigital,
    this.isAnalog,
    this.apiModuleType,
  });

  factory IoTModuleModel.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      return null;
    }

    bool? asBool(dynamic value) {
      if (value is bool) return value;
      return null;
    }

    return IoTModuleModel(
      moduleId: json['moduleId'] ?? '',
      nodeId: json['nodeId']?.toString(),
      moduleName: json['moduleName'] ?? '',
      topic: _nonEmptyString(json['topic']),
      responseTopic: json['responseTopic'],
      channel: json['channel']?.toString(),
      alias: json['alias'],
      pin: asInt(json['pin']),
      digitalPin: asInt(json['digitalPin']),
      analogPin: asInt(json['analogPin']),
      triggerPin: asInt(json['triggerPin']),
      echoPin: asInt(json['echoPin']),
      isFloating: asBool(json['isFloating']),
      isConnected: asBool(json['isConnected']),
      isDigital: asBool(json['isDigital']),
      isAnalog: asBool(json['isAnalog']),
      apiModuleType: json['moduleType'],
    );
  }

  /// Converts this data model to a domain [IoTModule] entity.
  IoTModule toEntity({String? commandTopic}) {
    final IoTEntityType dataType = IoTEntityMapper.fromString(moduleId);
    final isOutputModule =
        apiModuleType?.toLowerCase() == 'output' || dataType.isActuator;

    // Determine module type from explicit API field
    final IoTEntityPeripheral moduleType = isOutputModule
        ? IoTEntityPeripheral.actuator
        : IoTEntityPeripheral.sensor;
    final sharedCommandTopic = _nonEmptyString(commandTopic);
    final dataTopic = isOutputModule ? null : topic;

    // Use alias as display name if available, otherwise moduleName
    final displayName = (alias != null && alias!.isNotEmpty)
        ? alias!
        : moduleName;

    return IoTModule(
      id: moduleId,
      nodeId: nodeId,
      name: displayName,
      topic: dataTopic,
      commandTopic: isOutputModule ? sharedCommandTopic : null,
      responseTopic: responseTopic,
      channel: channel,
      moduleType: moduleType,
      entityType: dataType,
      pin: pin,
      digitalPin: digitalPin,
      analogPin: analogPin,
      triggerPin: triggerPin,
      echoPin: echoPin,
      isFloating: isFloating,
      isConnected: isConnected,
      isDigital: isDigital,
      isAnalog: isAnalog,
    );
  }

  static String? _nonEmptyString(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }
}
