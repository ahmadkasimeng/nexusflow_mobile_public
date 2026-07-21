import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';

void main() {
  test('round-trips a notification focus target through query parameters', () {
    const target = FlowFocusTarget(
      notificationId: 'notification-1',
      severity: PushNotificationSeverity.critical,
      nodeId: 'node-7',
      moduleId: 'MQ2-Sensor',
    );

    final restored = FlowFocusTarget.fromQueryParameters(
      target.toQueryParameters(),
    );

    expect(restored, isNotNull);
    expect(restored!.notificationId, 'notification-1');
    expect(restored.severity, PushNotificationSeverity.critical);
    expect(restored.nodeId, 'node-7');
    expect(restored.moduleId, 'MQ2-Sensor');
  });

  test('ignores query parameters that do not identify a module', () {
    final restored = FlowFocusTarget.fromQueryParameters({
      FlowFocusTarget.notificationIdQueryKey: 'notification-1',
      FlowFocusTarget.severityQueryKey: 'warning',
    });

    expect(restored, isNull);
  });
}
