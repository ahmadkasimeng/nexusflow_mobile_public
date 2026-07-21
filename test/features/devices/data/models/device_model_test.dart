import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_model.dart';

void main() {
  group('DeviceModel.fromJson', () {
    test('parses id and MQTT topic fields from getDevices response', () {
      final model = DeviceModel.fromJson({
        '_id': 'device-1',
        'name': 'ESP32',
        'macAddress': 'AB:CD:EF:12:34:56',
        'status': 'active',
        'lastActiveAt': '2026-03-12T01:22:27.537Z',
        'activeFlowId': 'flow-1',
        'resetWifiTopic': 'esp/AB:CD:EF:12:34:56/resetwifi',
        'deviceOnlineStatusTopic': 'client/AB:CD:EF:12:34:56/online',
        'deviceMetricsTopic': 'client/AB:CD:EF:12:34:56/metrics',
      });

      expect(model.id, 'device-1');
      expect(model.name, 'ESP32');
      expect(model.macAddress, 'AB:CD:EF:12:34:56');
      expect(model.activeFlowId, 'flow-1');
      expect(model.resetWifiTopic, 'esp/AB:CD:EF:12:34:56/resetwifi');
      expect(model.deviceOnlineStatusTopic, 'client/AB:CD:EF:12:34:56/online');
      expect(model.lastActiveAt, DateTime.parse('2026-03-12T01:22:27.537Z'));
    });

    test('falls back to deviceId when _id is absent', () {
      final model = DeviceModel.fromJson({
        'deviceId': 'device-2',
        'name': 'ESP32 #2',
        'macAddress': '11:22:33:44:55:66',
        'status': 'active',
        'lastActiveAt': '2026-03-12T01:22:27.537Z',
      });

      expect(model.id, 'device-2');
    });
  });
}
