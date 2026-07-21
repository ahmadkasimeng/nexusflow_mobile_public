/// MQTT command codes used by the ESP32 firmware.
class MqttCommandCodes {
  static const int digitalWrite = 0x11; // 17
  static const int analogWrite = 0x21; // 33
  static const int dacWrite = 0x24; // 36
  static const int servoPosition = 0x42; // 66
}

/// Builds the JSON payload for an MQTT command to `esp/cmd`.
///
/// The [topic] field tells the ESP32 where to publish its response.
/// This should be the module's `responseTopic` from the API.
class MqttCommand {
  final int cmd;
  final int pin;
  final int value;
  final String topic;

  const MqttCommand({
    required this.cmd,
    required this.pin,
    required this.value,
    required this.topic,
  });

  Map<String, dynamic> toJson() {
    return {
      'command': {'cmd': cmd, 'pin': pin, 'value': value, 'topic': topic},
    };
  }
}
