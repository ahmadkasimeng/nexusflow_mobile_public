import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';

void main() {
  group('PushNotificationPayloadModel', () {
    test('normalizes snake_case notification payload keys', () {
      final model = PushNotificationPayloadModel.fromMap({
        'notification_id': 'n-1',
        'user_id': 'u-1',
        'flow_id': 'f-1',
        'device_id': 'd-1',
        'node_id': 'node-1',
        'module_id': 'MQ2-Sensor',
        'rule_id': 'r-1',
        'incident_id': 'i-1',
        'target_route': '/ignored',
        'severity': 'critical',
        'title': 'Gas Alert',
        'body': 'MQ2 threshold crossed',
        'timestamp': '2026-05-02T10:15:00Z',
      });

      expect(model.id, 'n-1');
      expect(model.userId, 'u-1');
      expect(model.flowId, 'f-1');
      expect(model.deviceId, 'd-1');
      expect(model.nodeId, 'node-1');
      expect(model.moduleId, 'MQ2-Sensor');
      expect(model.ruleId, 'r-1');
      expect(model.incidentId, 'i-1');
      expect(model.targetRoute, '/ignored');
      expect(model.severity, PushNotificationSeverity.critical);
      expect(model.data['flowId'], 'f-1');
      expect(model.data['flow_id'], 'f-1');
    });

    test('normalizes camelCase notification payload keys', () {
      final model = PushNotificationPayloadModel.fromMap({
        'notificationId': 'n-2',
        'userId': 'u-2',
        'flowId': 'f-2',
        'deviceId': 'd-2',
        'nodeId': 'node-2',
        'moduleId': 'DHT22',
        'ruleId': 'r-2',
        'incidentId': 'i-2',
        'targetRoute': '/ignored',
        'severity': 'warn',
        'title': 'Warning',
        'body': 'Take a look',
      });

      expect(model.id, 'n-2');
      expect(model.userId, 'u-2');
      expect(model.flowId, 'f-2');
      expect(model.nodeId, 'node-2');
      expect(model.moduleId, 'DHT22');
      expect(model.severity, PushNotificationSeverity.warning);
      expect(model.toMap()['notification_id'], 'n-2');
      expect(model.toMap()['notificationId'], 'n-2');
      expect(model.toMap()['node_id'], 'node-2');
      expect(model.toMap()['module_id'], 'DHT22');
    });

    test('uses safe defaults when optional fields are missing', () {
      final model = PushNotificationPayloadModel.fromMap(
        const {},
        fallbackId: 'message-id',
      );

      expect(model.id, 'message-id');
      expect(model.title, 'NexusFlow Update');
      expect(model.body, 'A NexusFlow notification was received.');
      expect(model.severity, PushNotificationSeverity.info);
      expect(model.userId, isNull);
      expect(model.flowId, isNull);
    });
  });
}
