import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';

const Object _unset = Object();

/// Represents the type of an IoT module.

/// Domain entity representing a single IoT module in a flow dashboard.
class IoTModule {
  final String id;
  final String? nodeId;
  final String name;
  final String? topic;
  final String? commandTopic;
  final String? responseTopic;
  final String? channel;
  final IoTEntityPeripheral moduleType;
  final IoTEntityType entityType;
  final int? pin;
  final int? digitalPin;
  final int? analogPin;
  final int? triggerPin;
  final int? echoPin;
  final bool? isFloating;
  final bool? isConnected;
  final bool? isDigital;
  final bool? isAnalog;
  final Map<String, dynamic> outputResponse;

  const IoTModule({
    required this.id,
    this.nodeId,
    required this.name,
    this.topic,
    this.commandTopic,
    this.responseTopic,
    this.channel,
    required this.moduleType,
    required this.entityType,
    this.pin,
    this.digitalPin,
    this.analogPin,
    this.triggerPin,
    this.echoPin,
    this.isFloating,
    this.isConnected,
    this.isDigital,
    this.isAnalog,
    this.outputResponse = const {},
  });

  bool get isUiControllable => isFloating != false;

  bool get hasCommandTopic =>
      commandTopic != null && commandTopic!.trim().isNotEmpty;

  String get instanceId {
    final trimmedNodeId = nodeId?.trim();
    if (trimmedNodeId != null && trimmedNodeId.isNotEmpty) {
      return trimmedNodeId;
    }
    return id;
  }

  bool get supportsOutputControlMode =>
      moduleType == IoTEntityPeripheral.actuator &&
      entityType.isActuator &&
      isConnected == true &&
      nodeId != null &&
      nodeId!.trim().isNotEmpty;

  /// Returns a copy with updated current value.
  IoTModule copyWith({
    Map<String, dynamic>? outputResponse,
    Object? isFloating = _unset,
    Object? isConnected = _unset,
  }) {
    return IoTModule(
      id: id,
      nodeId: nodeId,
      name: name,
      topic: topic,
      commandTopic: commandTopic,
      responseTopic: responseTopic,
      channel: channel,
      moduleType: moduleType,
      entityType: entityType,
      pin: pin,
      digitalPin: digitalPin,
      analogPin: analogPin,
      triggerPin: triggerPin,
      echoPin: echoPin,
      isFloating: identical(isFloating, _unset)
          ? this.isFloating
          : isFloating as bool?,
      isConnected: identical(isConnected, _unset)
          ? this.isConnected
          : isConnected as bool?,
      isDigital: isDigital,
      isAnalog: isAnalog,
      outputResponse: outputResponse ?? this.outputResponse,
    );
  }
}
