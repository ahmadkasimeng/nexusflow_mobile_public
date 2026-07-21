/// Local-network operations sent directly to the ESP32 setup access point.
abstract interface class Esp32ProvisioningDataSource {
  Future<void> provisionDevice({
    required String ssid,
    required String password,
    required String code,
    required String espName,
    required String backendUrl,
    required String mqttServer,
    required int mqttPort,
    required bool mqttUseTls,
  });
}
