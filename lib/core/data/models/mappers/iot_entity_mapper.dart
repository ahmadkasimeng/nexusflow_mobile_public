import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';

class IoTEntityMapper {
  /// Converts the raw server 'moduleId' string into our explicit explicit Core Enum.
  static IoTEntityType fromString(String moduleId) {
    // Exact matching is safer and faster than .contains()
    switch (moduleId) {
      case 'Soil-Sensor':
        return IoTEntityType.soilSensor;
      case 'Rain-Sensor':
        return IoTEntityType.rainSensor;
      case 'MQ2-Sensor':
        return IoTEntityType.mq2Sensor;
      case 'PIR-Sensor':
        return IoTEntityType.pirSensor;
      case 'Ultrasonic-Sensor':
        return IoTEntityType.ultrasonicSensor;
      case 'DHT-Sensor-11':
        return IoTEntityType.dht11;
      case 'DHT-Sensor-22':
        return IoTEntityType.dht22;
      case 'ESP32-gpio-output-led':
        return IoTEntityType.ledOutput;
      case 'ESP32-gpio-output-dac':
        return IoTEntityType.dacOutput;
      case 'ESP32-gpio-output-pwm':
        return IoTEntityType.pwmOutput;
      case 'ESP32-gpio-output-servo':
        return IoTEntityType.servoMotor;
      case 'ESP32-gpio-output':
        return IoTEntityType.digitalOutput;
      case 'ESP32-gpio-input-analog':
        return IoTEntityType.analogInput;
      case 'ESP32-gpio-input-pullup':
        return IoTEntityType.digitalInputPullup;
      case 'ESP32-gpio-input':
        return IoTEntityType.digitalInput;
      case 'logic-function':
        return IoTEntityType.logicFunction;
      case 'mqtt-in':
        return IoTEntityType.flowBridgeIn;
      case 'mqtt-out':
        return IoTEntityType.flowBridgeOut;
      default:
        return IoTEntityType.unknown;
    }
  }
}
