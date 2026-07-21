import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';

class FlowModel extends FlowMetadata {
  const FlowModel({
    required super.id,
    required super.name,
    required super.userId,
    required super.isNotificationsEnabled,
  });

  factory FlowModel.fromJson(Map<String, dynamic> json) {
    return FlowModel(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      userId: json['userId'] ?? '',
      isNotificationsEnabled:
          json['isNotificationsEnabled'] ??
          json['notificationsEnabled'] != false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'name': name,
      'userId': userId,
      'isNotificationsEnabled': isNotificationsEnabled,
    };
  }
}
