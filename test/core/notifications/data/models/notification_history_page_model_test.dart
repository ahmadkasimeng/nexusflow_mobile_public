import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/notification_history_page_model.dart';

void main() {
  group('NotificationHistoryPageModel', () {
    test('flattens nested backend data into push notification payloads', () {
      final page = NotificationHistoryPageModel.fromJson({
        'items': [
          {
            'id': 'n-1',
            'user_id': 'u-1',
            'incident_id': 'incident-1',
            'severity': 'critical',
            'title': 'Gas Leak Alert',
            'body': 'MQ2 analog level exceeded threshold',
            'data': {
              'flow_id': 'flow-1',
              'node_id': 'node-1',
              'module_id': 'MQ2-Sensor',
              'target_route': '/devices/device-1',
              'timestamp': '2026-05-09T12:53:27.636Z',
            },
            'sent_at': '2026-05-09T12:53:27.636Z',
            'received_at': '2026-05-09T12:53:30.363Z',
            'handled_at': '2026-05-09T12:59:26.203Z',
            'type': 'alert',
            'createdAt': '2026-05-09T12:53:28.622Z',
          },
        ],
        'page': 1,
        'limit': 5,
        'hasMore': true,
      });

      final notification = page.items.single;

      expect(page.page, 1);
      expect(page.limit, 5);
      expect(page.hasMore, isTrue);
      expect(notification.id, 'n-1');
      expect(notification.flowId, 'flow-1');
      expect(notification.targetRoute, '/devices/device-1');
      expect(notification.data['handled_at'], '2026-05-09T12:59:26.203Z');
      expect(notification.data['node_id'], 'node-1');
      expect(notification.type, 'alert');
    });
  });
}
