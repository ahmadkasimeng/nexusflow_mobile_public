import 'package:flutter/material.dart';
import 'package:flutter_flow_chart/flutter_flow_chart.dart';
import 'package:nexusflow_mobile/core/common/widgets/iot_module_icon.dart';
import 'package:nexusflow_mobile/core/data/models/mappers/iot_entity_mapper.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';

class BlueprintNodeViewData {
  final IoTNode node;
  final List<String> targetFlowNames;

  const BlueprintNodeViewData({
    required this.node,
    this.targetFlowNames = const [],
  });
}

class BlueprintNodeWidget extends StatelessWidget {
  final FlowElement<BlueprintNodeViewData> element;

  const BlueprintNodeWidget({super.key, required this.element});

  @override
  Widget build(BuildContext context) {
    final node = element.elementData?.node;
    if (node == null) {
      final colorScheme = Theme.of(context).colorScheme;
      return SizedBox(
        width: element.size.width,
        height: element.size.height,
        child: _NodeFrame(
          handlerSize: element.handlerSize,
          child: Center(
            child: Icon(
              Icons.question_mark,
              size: 24,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final entityType = IoTEntityMapper.fromString(node.moduleId);
    final iconData = _resolveIcon(entityType);
    final targetFlowNames = element.elementData?.targetFlowNames ?? const [];
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: element.size.width,
      height: element.size.height,
      child: _NodeFrame(
        ports: node.ports,
        handlerSize: element.handlerSize,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: entityType == IoTEntityType.flowBridgeOut ? 156 : 130,
            height: entityType == IoTEntityType.flowBridgeOut ? 112 : 92,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(iconData, size: 22, color: colorScheme.primary),
                  const SizedBox(height: 6),
                  Text(
                    node.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (_primarySubtitle(node) != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      _primarySubtitle(node)!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (entityType == IoTEntityType.flowBridgeOut &&
                      targetFlowNames.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    _TargetFlowsPreview(names: targetFlowNames),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _resolveIcon(IoTEntityType type) {
    if (type == IoTEntityType.unknown) {
      return Icons.question_mark;
    }

    return type.getIcon();
  }

  String? _primarySubtitle(IoTNode node) {
    final entityType = IoTEntityMapper.fromString(node.moduleId);
    if (entityType == IoTEntityType.flowBridgeIn ||
        entityType == IoTEntityType.flowBridgeOut) {
      return node.bridgeChannelSubtitle ?? node.ioSubtitle;
    }

    return node.ioSubtitle;
  }
}

class _TargetFlowsPreview extends StatelessWidget {
  final List<String> names;

  const _TargetFlowsPreview({required this.names});

  @override
  Widget build(BuildContext context) {
    final first = names.first;
    final extraCount = names.length - 1;
    final text = extraCount > 0 ? '$first +$extraCount' : first;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      constraints: const BoxConstraints(maxWidth: 132),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.call_split_rounded, size: 10, color: colorScheme.primary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NodeFrame extends StatelessWidget {
  final String? ports;
  final double handlerSize;
  final Widget child;

  const _NodeFrame({
    required this.child,
    required this.handlerSize,
    this.ports,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedPorts = ports?.trim().toLowerCase();
    final showLeftConnector = normalizedPorts != 'source';
    final showRightConnector = normalizedPorts != 'target';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(
                    context,
                  ).colorScheme.shadow.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: child,
          ),
        ),
        if (showLeftConnector)
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: Offset(-(handlerSize / 2), 0),
              child: _ConnectorDot(size: handlerSize),
            ),
          ),
        if (showRightConnector)
          Align(
            alignment: Alignment.centerRight,
            child: Transform.translate(
              offset: Offset(handlerSize / 2, 0),
              child: _ConnectorDot(size: handlerSize),
            ),
          ),
      ],
    );
  }
}

class _ConnectorDot extends StatelessWidget {
  final double size;

  const _ConnectorDot({required this.size});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colorScheme.primary,
        shape: BoxShape.circle,
      ),
    );
  }
}
