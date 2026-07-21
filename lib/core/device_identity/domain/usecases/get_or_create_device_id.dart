import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';

class GetOrCreateDeviceId {
  GetOrCreateDeviceId(this._repository);

  final DeviceIdentityRepository _repository;

  Future<String> call() {
    return _repository.getOrCreateDeviceId();
  }
}
