import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';

class FlowDetailedModel extends FlowDetailed {
  const FlowDetailedModel({
    required super.id,
    required super.name,
    required super.userId,
    required super.nodes,
    required super.edges,
    required super.viewport,
    super.createdAt,
    super.updatedAt,
    super.version,
  });

  factory FlowDetailedModel.fromJson(Map<String, dynamic> json) {
    final nodesJson = json['nodes'] as List<dynamic>? ?? const [];
    final edgesJson = json['edges'] as List<dynamic>? ?? const [];
    final viewportJson = json['viewport'] as Map<String, dynamic>? ?? const {};

    return FlowDetailedModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      nodes: nodesJson
          .whereType<Map<String, dynamic>>()
          .map(IoTNodeModel.fromJson)
          .map((model) => model.toEntity())
          .toList(),
      edges: edgesJson
          .whereType<Map<String, dynamic>>()
          .map(FlowEdgeModel.fromJson)
          .map((model) => model.toEntity())
          .toList(),
      viewport: FlowViewportModel.fromJson(viewportJson).toEntity(),
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
      version: _asInt(json['__v']),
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
}

class IoTNodeModel {
  final String id;
  final String type;
  final double x;
  final double y;
  final String moduleId;
  final String name;
  final String? alias;
  final String? ports;
  final String? iconDisplayName;
  final String? pinNumber;
  final String? channel;
  final List<String> targetFlowIds;

  const IoTNodeModel({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.moduleId,
    required this.name,
    this.alias,
    this.ports,
    this.iconDisplayName,
    this.pinNumber,
    this.channel,
    this.targetFlowIds = const [],
  });

  factory IoTNodeModel.fromJson(Map<String, dynamic> json) {
    final position = json['position'] as Map<String, dynamic>? ?? const {};
    final data = json['data'] as Map<String, dynamic>? ?? const {};
    final icon = data['icon'] as Map<String, dynamic>? ?? const {};
    final variables = data['variables'] as Map<String, dynamic>? ?? const {};

    return IoTNodeModel(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      x: _asDouble(position['x']),
      y: _asDouble(position['y']),
      moduleId: (data['moduleId'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      alias: data['alias']?.toString(),
      ports: data['ports']?.toString(),
      iconDisplayName: icon['displayName']?.toString(),
      pinNumber: _extractPinNumber(variables),
      channel: _extractText(variables['channel']),
      targetFlowIds: _extractTargetFlowIds(variables['targetFlowIds']),
    );
  }

  IoTNode toEntity() {
    return IoTNode(
      id: id,
      type: type,
      x: x,
      y: y,
      moduleId: moduleId,
      name: name,
      alias: alias,
      ports: ports,
      iconDisplayName: iconDisplayName,
      pinNumber: pinNumber,
      channel: channel,
      targetFlowIds: targetFlowIds,
    );
  }

  static double _asDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String? _extractPinNumber(Map<String, dynamic> variables) {
    return _extractText(variables['pinNumber']);
  }

  static String? _extractText(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static List<String> _extractTargetFlowIds(dynamic value) {
    if (value == null) return const [];
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    return value
        .toString()
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
}

class FlowEdgeModel {
  final String id;
  final String source;
  final String target;
  final bool animated;

  const FlowEdgeModel({
    required this.id,
    required this.source,
    required this.target,
    required this.animated,
  });

  factory FlowEdgeModel.fromJson(Map<String, dynamic> json) {
    return FlowEdgeModel(
      id: (json['id'] ?? '').toString(),
      source: (json['source'] ?? '').toString(),
      target: (json['target'] ?? '').toString(),
      animated: json['animated'] == true,
    );
  }

  FlowEdge toEntity() {
    return FlowEdge(id: id, source: source, target: target, animated: animated);
  }
}

class FlowViewportModel {
  final double x;
  final double y;
  final double zoom;

  const FlowViewportModel({
    required this.x,
    required this.y,
    required this.zoom,
  });

  factory FlowViewportModel.fromJson(Map<String, dynamic> json) {
    return FlowViewportModel(
      x: _asDouble(json['x']),
      y: _asDouble(json['y']),
      zoom: _asDouble(json['zoom'], fallback: 1),
    );
  }

  FlowViewport toEntity() {
    return FlowViewport(x: x, y: y, zoom: zoom);
  }

  static double _asDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
