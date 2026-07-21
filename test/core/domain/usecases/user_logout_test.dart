import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/device_identity/domain/repositories/device_identity_repository.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';
import 'package:nexusflow_mobile/core/domain/usecases/user_logout.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockDeviceIdentityRepository extends Mock
    implements DeviceIdentityRepository {}

void main() {
  test('device-id failure still performs authoritative local logout', () async {
    final authRepository = _MockAuthRepository();
    final deviceIdentityRepository = _MockDeviceIdentityRepository();
    when(
      () => deviceIdentityRepository.getOrCreateDeviceId(),
    ).thenThrow(StateError('secure storage unavailable'));
    when(
      () => authRepository.logout(deviceId: null),
    ).thenAnswer((_) async => const Right(null));
    final useCase = UserLogoutUseCase(
      authRepository: authRepository,
      deviceIdentityRepository: deviceIdentityRepository,
    );

    final result = await useCase(NoParams());

    expect(result.isRight(), isTrue);
    verify(() => authRepository.logout(deviceId: null)).called(1);
  });
}
