import 'package:nexusflow_mobile/core/device_identity/data/datasources/device_identity_local_data_source.dart';
import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';

class DeviceIdentityRepositoryImpl implements DeviceIdentityRepository {
  DeviceIdentityRepositoryImpl(this._localDataSource);

  final DeviceIdentityLocalDataSource _localDataSource;

  @override
  Future<String> getOrCreateDeviceId() {
    return _localDataSource.getOrCreateDeviceId();
  }
}
