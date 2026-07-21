import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class UserLogoutUseCase implements UseCase<void, NoParams> {
  UserLogoutUseCase({
    required AuthRepository authRepository,
    required DeviceIdentityRepository deviceIdentityRepository,
  }) : _authRepository = authRepository,
       _deviceIdentityRepository = deviceIdentityRepository;

  final AuthRepository _authRepository;
  final DeviceIdentityRepository _deviceIdentityRepository;

  @override
  Future<Either<Failure, void>> call(NoParams params) async {
    String? deviceId;
    try {
      deviceId = await _deviceIdentityRepository.getOrCreateDeviceId();
    } catch (_) {
      // Device deregistration is best-effort. Local auth deletion must still
      // run when device identity storage is unavailable.
    }
    return _authRepository.logout(deviceId: deviceId);
  }
}
