import 'package:dartz/dartz.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_device_registration.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_device_registration_repository.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_notification_token_provider.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';

class RegisterPushDevice implements UseCase<void, RegisterPushDeviceParams> {
  RegisterPushDevice({
    required PushDeviceRegistrationRepository registrationRepository,
    required DeviceIdentityRepository deviceIdentityRepository,
    required PushNotificationTokenProvider tokenProvider,
    required PackageInfo packageInfo,
  }) : _registrationRepository = registrationRepository,
       _deviceIdentityRepository = deviceIdentityRepository,
       _tokenProvider = tokenProvider,
       _packageInfo = packageInfo;

  final PushDeviceRegistrationRepository _registrationRepository;
  final DeviceIdentityRepository _deviceIdentityRepository;
  final PushNotificationTokenProvider _tokenProvider;
  final PackageInfo _packageInfo;

  @override
  Future<Either<Failure, void>> call(RegisterPushDeviceParams params) async {
    if (params.cancellation.isCancelled) return _cancelled();
    final deviceId = await _deviceIdentityRepository.getOrCreateDeviceId();
    if (params.cancellation.isCancelled) return _cancelled();
    final fcmToken = await _tokenProvider.getToken();
    if (params.cancellation.isCancelled) return _cancelled();

    if (fcmToken == null || fcmToken.trim().isEmpty) {
      return Left(Failure('FCM token is not available yet.'));
    }

    return _registrationRepository.registerDevice(
      PushDeviceRegistration(
        deviceId: deviceId,
        platform: 'android',
        fcmToken: fcmToken,
        appVersion: _packageInfo.version,
        locale: 'en-US',
      ),
      cancellation: params.cancellation,
    );
  }

  Either<Failure, void> _cancelled() =>
      Left(Failure('Push device registration was cancelled'));
}

final class RegisterPushDeviceParams {
  const RegisterPushDeviceParams({required this.cancellation});

  final PushDeviceRegistrationCancellation cancellation;
}
