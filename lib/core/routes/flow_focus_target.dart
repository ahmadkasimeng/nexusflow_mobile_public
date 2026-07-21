import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

class FlowFocusTarget {
  const FlowFocusTarget({
    required this.notificationId,
    required this.severity,
    this.nodeId,
    this.moduleId,
  });

  static const notificationIdQueryKey = 'focusNotificationId';
  static const severityQueryKey = 'focusSeverity';
  static const nodeIdQueryKey = 'focusNodeId';
  static const moduleIdQueryKey = 'focusModuleId';

  final String notificationId;
  final PushNotificationSeverity severity;
  final String? nodeId;
  final String? moduleId;

  bool get hasTarget => _hasText(nodeId) || _hasText(moduleId);

  Map<String, String> toQueryParameters() {
    if (!hasTarget) return const {};

    return {
      notificationIdQueryKey: notificationId,
      severityQueryKey: severity.rawValue,
      if (_hasText(nodeId)) nodeIdQueryKey: nodeId!.trim(),
      if (_hasText(moduleId)) moduleIdQueryKey: moduleId!.trim(),
    };
  }

  static FlowFocusTarget? fromQueryParameters(Map<String, String> query) {
    final notificationId = query[notificationIdQueryKey]?.trim();
    final nodeId = query[nodeIdQueryKey]?.trim();
    final moduleId = query[moduleIdQueryKey]?.trim();
    if (!_hasText(notificationId) ||
        (!_hasText(nodeId) && !_hasText(moduleId))) {
      return null;
    }

    return FlowFocusTarget(
      notificationId: notificationId!,
      severity: PushNotificationSeverity.fromRaw(query[severityQueryKey]),
      nodeId: _hasText(nodeId) ? nodeId : null,
      moduleId: _hasText(moduleId) ? moduleId : null,
    );
  }

  static bool _hasText(String? value) =>
      value != null && value.trim().isNotEmpty;
}
