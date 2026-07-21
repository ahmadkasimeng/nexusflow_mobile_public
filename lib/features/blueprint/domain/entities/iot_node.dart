class IoTNode {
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

  const IoTNode({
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

  String get displayName {
    if (alias != null && alias!.trim().isNotEmpty) {
      return alias!.trim();
    }

    if (name.trim().isNotEmpty) {
      return name.trim();
    }

    return 'Unknown Module';
  }

  String? get ioSubtitle {
    final normalizedPorts = ports?.trim().toLowerCase();
    if (normalizedPorts != 'source' && normalizedPorts != 'target') {
      return null;
    }

    final ioLabel = normalizedPorts == 'source' ? 'Input' : 'Output';
    final pin = pinNumber?.trim();
    if (pin != null && pin.isNotEmpty) {
      return 'Pin $pin · $ioLabel';
    }

    return ioLabel;
  }

  String? get bridgeChannelSubtitle {
    final value = channel?.trim();
    if (value == null || value.isEmpty) return null;
    return 'Channel: $value';
  }
}

class FlowEdge {
  final String id;
  final String source;
  final String target;
  final bool animated;

  const FlowEdge({
    required this.id,
    required this.source,
    required this.target,
    required this.animated,
  });
}

class FlowViewport {
  final double x;
  final double y;
  final double zoom;

  const FlowViewport({required this.x, required this.y, required this.zoom});
}
