import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/devices/data/datasources/device_remote_data_sources.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_model.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_status_model.dart';
import 'package:nexusflow_mobile/features/devices/data/repositories/device_repository_impl.dart';

class MockDeviceRemoteDataSource extends Mock
    implements DeviceRemoteDataSource {}

void main() {
  late MockDeviceRemoteDataSource mockRemoteDataSource;
  late DeviceRepositoryImpl repository;

  setUp(() {
    mockRemoteDataSource = MockDeviceRemoteDataSource();
    repository = DeviceRepositoryImpl(remoteDataSource: mockRemoteDataSource);
  });

  group('getDevicesPage', () {
    test('returns Right when remote data source succeeds', () async {
      final devices = [
        DeviceModel(
          id: 'device-1',
          name: 'ESP32',
          macAddress: 'AB:CD',
          status: 'active',
          lastActiveAt: DateTime.parse('2026-03-12T01:22:27.537Z'),
          resetWifiTopic: 'esp/AB:CD/resetwifi',
          deviceOnlineStatusTopic: 'client/AB:CD/online',
        ),
      ];

      when(
        () => mockRemoteDataSource.getDevicesPage(
          const PaginationQuery(page: 1, limit: 10),
        ),
      ).thenAnswer(
        (_) async => PaginatedResult<DeviceModel>(
          data: devices,
          total: 1,
          page: 1,
          limit: 10,
          totalPages: 1,
        ),
      );

      final result = await repository.getDevicesPage(
        const PaginationQuery(page: 1, limit: 10),
      );

      expect(result.isRight(), true);
      final page = result.getOrElse(
        () => throw StateError('Expected paginated devices'),
      );
      expect(page.data, devices);
      expect(page.page, 1);
      expect(page.totalPages, 1);
    });

    test(
      'returns Left when remote data source throws ServerException',
      () async {
        when(
          () => mockRemoteDataSource.getDevicesPage(
            const PaginationQuery(page: 1, limit: 10),
          ),
        ).thenThrow(ServerException('network error'));

        final result = await repository.getDevicesPage(
          const PaginationQuery(page: 1, limit: 10),
        );

        expect(result.isLeft(), true);
        result.fold(
          (failure) => expect(failure.message, 'network error'),
          (_) {},
        );
      },
    );
  });

  group('subscribeToDeviceStatus', () {
    test('emits Right status values from remote stream', () async {
      final status = DeviceStatusModel(
        deviceId: 'device-1',
        isOnline: true,
        lastSeen: DateTime(2026, 3, 12),
      );
      when(
        () => mockRemoteDataSource.subscribeToDeviceStatus(
          'device-1',
          'client/AB:CD/online',
        ),
      ).thenAnswer((_) => Stream.value(status));

      final result = await repository
          .subscribeToDeviceStatus('device-1', 'client/AB:CD/online')
          .first;

      expect(result.isRight(), true);
      expect(
        result.getOrElse(() => throw StateError('expected right')),
        status,
      );
    });

    test('emits Left when remote stream throws ServerException', () async {
      when(
        () => mockRemoteDataSource.subscribeToDeviceStatus(
          'device-1',
          'client/AB:CD/online',
        ),
      ).thenAnswer(
        (_) =>
            Stream<DeviceStatusModel>.error(ServerException('status failed')),
      );

      final result = await repository
          .subscribeToDeviceStatus('device-1', 'client/AB:CD/online')
          .first;

      expect(result.isLeft(), true);
      result.fold(
        (failure) => expect(failure.message, 'status failed'),
        (_) {},
      );
    });
  });

  group('resetDeviceWifi', () {
    test('forwards backend-provided topic to data source', () async {
      when(
        () => mockRemoteDataSource.resetDeviceWifi('esp/AB:CD/resetwifi'),
      ).thenAnswer((_) async {});

      final result = await repository.resetDeviceWifi('esp/AB:CD/resetwifi');

      expect(result, const Right(null));
      verify(
        () => mockRemoteDataSource.resetDeviceWifi('esp/AB:CD/resetwifi'),
      ).called(1);
    });
  });

  group('unlinkFlowFromDevice', () {
    test(
      'forwards device id to data source and returns success message',
      () async {
        when(
          () => mockRemoteDataSource.unlinkFlowFromDevice('device-1'),
        ).thenAnswer((_) async => 'Device unlinked from flow successfully');

        final result = await repository.unlinkFlowFromDevice('device-1');

        expect(result, const Right('Device unlinked from flow successfully'));
        verify(
          () => mockRemoteDataSource.unlinkFlowFromDevice('device-1'),
        ).called(1);
      },
    );

    test('returns Left when data source throws ServerException', () async {
      when(
        () => mockRemoteDataSource.unlinkFlowFromDevice('device-1'),
      ).thenThrow(ServerException('Unauthorized'));

      final result = await repository.unlinkFlowFromDevice('device-1');

      expect(result.isLeft(), true);
      result.fold((failure) => expect(failure.message, 'Unauthorized'), (_) {});
    });
  });
}
