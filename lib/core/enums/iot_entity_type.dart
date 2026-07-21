enum IoTEntityType {
  soilSensor,
  rainSensor,
  mq2Sensor,
  pirSensor,
  dht11,
  dht22,
  ultrasonicSensor,
  ledOutput,
  dacOutput,
  pwmOutput,
  servoMotor,
  digitalOutput,
  analogInput,
  digitalInputPullup,
  digitalInput,
  logicFunction,
  flowBridgeIn,
  flowBridgeOut,
  unknown; // Always good to have a fallback!

  bool get isSensor =>
      this == soilSensor ||
      this == rainSensor ||
      this == mq2Sensor ||
      this == pirSensor ||
      this == dht11 ||
      this == dht22 ||
      this == ultrasonicSensor ||
      this == flowBridgeIn;
  bool get isActuator =>
      this == ledOutput ||
      this == dacOutput ||
      this == pwmOutput ||
      this == servoMotor ||
      this == digitalOutput;

  bool get isLogic =>
      this == logicFunction || this == flowBridgeIn || this == flowBridgeOut;
}

enum IoTEntityPeripheral { sensor, actuator }
