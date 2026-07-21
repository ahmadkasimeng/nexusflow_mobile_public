import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';

class FlowDetailed extends FlowMetadata {
  final List<IoTNode> nodes;
  final List<FlowEdge> edges;
  final FlowViewport viewport;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? version;

  const FlowDetailed({
    required super.id,
    required super.name,
    required super.userId,
    required this.nodes,
    required this.edges,
    required this.viewport,
    this.createdAt,
    this.updatedAt,
    this.version,
  });
}
