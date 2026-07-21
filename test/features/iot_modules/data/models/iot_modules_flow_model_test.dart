import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/features/iot_modules/data/models/iot_modules_flow_model.dart';

void main() {
  group('IoTModulesFlowModel', () {
    test('maps flow metadata and separates actuator command topics', () {
      final model = IoTModulesFlowModel.fromJson({
        '_id': 'ui-config-id',
        'flowId': 'flow-id',
        'deviceId': 'device-id',
        'gpioInputTaskName': 'GpioTask',
        'gpioOutputTaskName': 'GpioOutput',
        'commandTopic': 'esp/AA:BB:CC:11:22:33/cmd',
        'instantExecutionTopic': 'esp/AA:BB:CC:11:22:33/instant',
        'resetWifiTopic': 'esp/AA:BB:CC:11:22:33/resetwifi',
        'functionErrorTopicPattern': '/devices/AA:BB:CC:11:22:33/logic/error/+',
        'logicDebugTopic': '/devices/AA:BB:CC:11:22:33/logic/debug',
        'deviceOnlineStatusTopic': 'client/AA:BB:CC:11:22:33/online',
        'createdAt': '2026-03-14T16:31:14.557Z',
        'updatedAt': '2026-05-03T19:47:31.943Z',
        '__v': 1,
        'uiItems': [
          {
            'moduleId': 'Soil-Sensor',
            'moduleName': 'Soil Sensor',
            'topic': 'logic/input/soil',
            'moduleType': 'input',
            'pin': 4,
          },
          {
            'moduleId': 'ESP32-gpio-output-led',
            'moduleName': 'LED',
            'topic': 'module/local/cmd',
            'responseTopic': 'nexusflow/output/led',
            'moduleType': 'output',
            'pin': 17,
          },
        ],
      });

      final entity = model.toEntity();
      final sensor = entity.modules[0];
      final actuator = entity.modules[1];

      expect(entity.id, 'ui-config-id');
      expect(entity.flowId, 'flow-id');
      expect(entity.deviceId, 'device-id');
      expect(entity.gpioInputTaskName, 'GpioTask');
      expect(entity.gpioOutputTaskName, 'GpioOutput');
      expect(entity.commandTopic, 'esp/AA:BB:CC:11:22:33/cmd');
      expect(entity.instantExecutionTopic, 'esp/AA:BB:CC:11:22:33/instant');
      expect(entity.resetWifiTopic, 'esp/AA:BB:CC:11:22:33/resetwifi');
      expect(
        entity.functionErrorTopicPattern,
        '/devices/AA:BB:CC:11:22:33/logic/error/+',
      );
      expect(entity.logicDebugTopic, '/devices/AA:BB:CC:11:22:33/logic/debug');
      expect(entity.deviceOnlineStatusTopic, 'client/AA:BB:CC:11:22:33/online');
      expect(entity.version, 1);

      expect(sensor.moduleType, IoTEntityPeripheral.sensor);
      expect(sensor.topic, 'logic/input/soil');
      expect(actuator.moduleType, IoTEntityPeripheral.actuator);
      expect(actuator.topic, isNull);
      expect(actuator.commandTopic, 'esp/AA:BB:CC:11:22:33/cmd');
      expect(actuator.responseTopic, 'nexusflow/output/led');
    });

    test('keeps actuator commandTopic null when flow has no linked device', () {
      final model = IoTModulesFlowModel.fromJson({
        '_id': 'ui-config-id',
        'flowId': 'flow-id',
        'deviceId': null,
        'uiItems': [
          {
            'moduleId': 'ESP32-gpio-output-pwm',
            'moduleName': 'PWM Output',
            'responseTopic': 'nexusflow/output/pwm',
            'moduleType': 'output',
            'pin': 18,
          },
        ],
      });

      final actuator = model.toEntity().modules.single;

      expect(actuator.moduleType, IoTEntityPeripheral.actuator);
      expect(actuator.topic, isNull);
      expect(actuator.commandTopic, isNull);
      expect(actuator.hasCommandTopic, isFalse);
    });
  });
}
