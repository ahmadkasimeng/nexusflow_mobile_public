import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class DeviceIdentityLocalDataSource {
  Future<String> getOrCreateDeviceId();
}

class DeviceIdentityLocalDataSourceImpl
    implements DeviceIdentityLocalDataSource {
  DeviceIdentityLocalDataSourceImpl(this._secureStorage);

  static const String _deviceIdKey = 'nexusflow_mobile_device_id';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<String> getOrCreateDeviceId() async {
    final existing = await _secureStorage.read(key: _deviceIdKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing;
    }

    final generated = _generateDeviceId();
    await _secureStorage.write(key: _deviceIdKey, value: generated);
    return generated;
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final entropy = List<int>.generate(
      4,
      (_) => random.nextInt(0xffffffff),
    ).map((value) => value.toRadixString(16).padLeft(8, '0')).join();
    return 'mobile-${DateTime.now().millisecondsSinceEpoch}-$entropy';
  }
}
