import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/subscribe_device_metrics.dart';

class MockDeviceRepository extends Mock implements DeviceRepository {}

void main() {
  late MockDeviceRepository mockRepository;
  late SubscribeToDeviceMetrics useCase;

  setUp(() {
    mockRepository = MockDeviceRepository();
    useCase = SubscribeToDeviceMetrics(mockRepository);
  });

  test('forwards macAddress and metricsTopic to repository', () async {
    const params = MetricsParams(
      macAddress: 'AB:CD:EF:12:34:56',
      metricsTopic: 'client/AB:CD:EF:12:34:56/metrics',
    );
    final metrics = DeviceMetrics(
      macAddress: 'AB:CD:EF:12:34:56',
      core0: 10,
      core1: 20,
      ramSize: 1000,
      ramFree: 700,
    );

    when(
      () => mockRepository.subscribeToDeviceMetrics(
        'AB:CD:EF:12:34:56',
        'client/AB:CD:EF:12:34:56/metrics',
      ),
    ).thenAnswer((_) => Stream.value(Right(metrics)));

    final result = await useCase(params).first;

    expect(result, Right(metrics));
    verify(
      () => mockRepository.subscribeToDeviceMetrics(
        'AB:CD:EF:12:34:56',
        'client/AB:CD:EF:12:34:56/metrics',
      ),
    ).called(1);
  });
}
