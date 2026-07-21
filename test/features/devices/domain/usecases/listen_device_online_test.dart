import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/listen_device_online.dart';

class MockDeviceRepository extends Mock implements DeviceRepository {}

void main() {
  late MockDeviceRepository mockRepository;
  late SubscribeToDeviceStatus useCase;

  setUp(() {
    mockRepository = MockDeviceRepository();
    useCase = SubscribeToDeviceStatus(mockRepository);
  });

  test('forwards device id and status topic to repository', () async {
    const params = SubscribeParams(
      deviceId: 'device-1',
      statusTopic: 'client/AB:CD:EF/online',
    );
    final status = DeviceStatus(
      deviceId: 'device-1',
      isOnline: true,
      lastSeen: DateTime(2026, 3, 12),
    );
    when(
      () => mockRepository.subscribeToDeviceStatus(
        'device-1',
        'client/AB:CD:EF/online',
      ),
    ).thenAnswer((_) => Stream.value(Right(status)));

    final result = await useCase(params).first;

    expect(result, Right(status));
    verify(
      () => mockRepository.subscribeToDeviceStatus(
        'device-1',
        'client/AB:CD:EF/online',
      ),
    ).called(1);
  });
}
