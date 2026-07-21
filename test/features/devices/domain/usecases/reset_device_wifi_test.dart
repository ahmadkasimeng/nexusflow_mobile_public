import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/reset_device_wifi.dart';

class MockDeviceRepository extends Mock implements DeviceRepository {}

void main() {
  late MockDeviceRepository mockRepository;
  late ResetDeviceWifi useCase;

  setUp(() {
    mockRepository = MockDeviceRepository();
    useCase = ResetDeviceWifi(mockRepository);
  });

  test('forwards reset topic to repository', () async {
    const params = ResetDeviceWifiParams(
      resetWifiTopic: 'esp/AB:CD:EF/resetwifi',
    );
    when(
      () => mockRepository.resetDeviceWifi('esp/AB:CD:EF/resetwifi'),
    ).thenAnswer((_) async => const Right(null));

    final result = await useCase(params);

    expect(result, const Right(null));
    verify(
      () => mockRepository.resetDeviceWifi('esp/AB:CD:EF/resetwifi'),
    ).called(1);
  });
}
