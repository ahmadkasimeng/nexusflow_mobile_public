abstract interface class DeviceIdentityRepository {
  Future<String> getOrCreateDeviceId();
}
