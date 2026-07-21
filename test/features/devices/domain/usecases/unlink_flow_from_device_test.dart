import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/unlink_flow_from_device.dart';

class MockDeviceRepository extends Mock implements DeviceRepository {}

void main() {
  late MockDeviceRepository mockRepository;
  late UnlinkFlowFromDevice usecase;

  setUp(() {
    mockRepository = MockDeviceRepository();
    usecase = UnlinkFlowFromDevice(mockRepository);
  });

  test('calls repository with device id', () async {
    when(
      () => mockRepository.unlinkFlowFromDevice('device-1'),
    ).thenAnswer((_) async => const Right('Device unlinked'));

    final result = await usecase(const UnlinkFlowParams(deviceId: 'device-1'));

    expect(result, const Right('Device unlinked'));
    verify(() => mockRepository.unlinkFlowFromDevice('device-1')).called(1);
    verifyNoMoreInteractions(mockRepository);
  });
}
