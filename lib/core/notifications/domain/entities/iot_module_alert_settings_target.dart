import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';

class IotModuleAlertSettingsTarget {
  const IotModuleAlertSettingsTarget({
    required this.flowId,
    required this.moduleId,
    required this.moduleName,
    required this.entityType,
    required this.flowNotificationsEnabled,
    this.nodeId,
  });

  final String flowId;
  final String? nodeId;
  final String moduleId;
  final String moduleName;
  final IoTEntityType entityType;
  final bool flowNotificationsEnabled;

  bool get hasNodeId => nodeId != null && nodeId!.trim().isNotEmpty;
}
