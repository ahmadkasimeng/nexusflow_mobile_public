import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_gateway.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/devices/data/datasources/device_remote_data_sources.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_metrics_model.dart';
import 'package:nexusflow_mobile/features/devices/data/models/device_status_model.dart';

class MockDio extends Mock implements Dio {}

class MockMqttGateway extends Mock implements MqttGateway {}

void main() {
  late MockDio mockDio;
  late MockMqttGateway mockMqttGateway;
  late DeviceRemoteDataSourceImpl dataSource;

  setUp(() {
    mockDio = MockDio();
    mockMqttGateway = MockMqttGateway();
    when(
      () => mockDio.options,
    ).thenReturn(BaseOptions(baseUrl: 'https://api.test'));
    dataSource = DeviceRemoteDataSourceImpl(mockDio, mockMqttGateway);
  });

  group('getDevicesPage', () {
    test('returns parsed devices and pagination metadata', () async {
      when(
        () => mockDio.get(
          '/devices',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/devices'),
          statusCode: 200,
          data: {
            'data': [
              {
                '_id': 'device-1',
                'name': 'Wokwi Esp32',
                'macAddress': 'AB:CD:EF:12:34:56',
                'status': 'active',
                'lastActiveAt': '2026-03-12T01:22:27.537Z',
                'resetWifiTopic': 'esp/AB:CD:EF:12:34:56/resetwifi',
                'deviceOnlineStatusTopic': 'client/AB:CD:EF:12:34:56/online',
                'deviceMetricsTopic': 'client/AB:CD:EF:12:34:56/metrics',
              },
            ],
            'total': 1,
            'page': 1,
            'limit': 10,
            'totalPages': 1,
          },
        ),
      );

      final page = await dataSource.getDevicesPage(
        const PaginationQuery(page: 1, limit: 10),
      );

      expect(page.data, hasLength(1));
      expect(page.page, 1);
      expect(page.totalPages, 1);
      expect(page.hasMore, false);
      expect(page.data.first.id, 'device-1');
      expect(page.data.first.resetWifiTopic, 'esp/AB:CD:EF:12:34:56/resetwifi');
      expect(
        page.data.first.deviceOnlineStatusTopic,
        'client/AB:CD:EF:12:34:56/online',
      );
      expect(
        page.data.first.deviceMetricsTopic,
        'client/AB:CD:EF:12:34:56/metrics',
      );

      verify(
        () =>
            mockDio.get('/devices', queryParameters: {'page': 1, 'limit': 10}),
      ).called(1);
    });

    test('throws ServerException for malformed paginated payload', () async {
      when(
        () => mockDio.get(
          '/devices',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/devices'),
          statusCode: 200,
          data: {
            'data': [],
            'total': 1,
            'page': 1,
            'limit': 10,
            // Missing totalPages
          },
        ),
      );

      expect(
        () => dataSource.getDevicesPage(
          const PaginationQuery(page: 1, limit: 10),
        ),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('subscribeToDeviceStatus', () {
    test(
      'subscribes using provided topic and maps payload to status model',
      () async {
        const topic = 'client/AB:CD:EF:12:34:56/online';
        when(() => mockMqttGateway.subscribeText(topic)).thenAnswer(
          (_) => Stream.value(
            jsonEncode({'online': true, 'timestamp': 1710180000}),
          ),
        );

        await expectLater(
          dataSource.subscribeToDeviceStatus('device-1', topic),
          emits(
            isA<DeviceStatusModel>()
                .having((s) => s.deviceId, 'deviceId', 'device-1')
                .having((s) => s.isOnline, 'isOnline', true),
          ),
        );

        verify(() => mockMqttGateway.subscribeText(topic)).called(1);
      },
    );

    test('throws ServerException when MQTT stream fails', () async {
      const topic = 'client/AB:CD:EF:12:34:56/online';
      when(
        () => mockMqttGateway.subscribeText(topic),
      ).thenAnswer((_) => Stream<String>.error(Exception('boom')));

      expect(
        dataSource.subscribeToDeviceStatus('device-1', topic).first,
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('subscribeToDeviceMetrics', () {
    test(
      'subscribes using provided metrics topic and preserves mac address',
      () async {
        const metricsTopic = 'client/AB:CD:EF:12:34:56/metrics';
        const macAddress = 'AB:CD:EF:12:34:56';

        when(() => mockMqttGateway.subscribeText(metricsTopic)).thenAnswer(
          (_) => Stream.value(
            jsonEncode({
              'core0': 10.0,
              'core1': 20.0,
              'size': 1000,
              'free': 700,
            }),
          ),
        );

        await expectLater(
          dataSource.subscribeToDeviceMetrics(macAddress, metricsTopic),
          emits(
            isA<DeviceMetricsModel>()
                .having((m) => m.macAddress, 'macAddress', macAddress)
                .having((m) => m.ramSize, 'ramSize', 1000)
                .having((m) => m.ramFree, 'ramFree', 700),
          ),
        );

        verify(() => mockMqttGateway.subscribeText(metricsTopic)).called(1);
      },
    );
  });

  group('resetDeviceWifi', () {
    test('publishes empty payload to the provided reset topic', () async {
      const resetTopic = 'esp/AB:CD:EF:12:34:56/resetwifi';
      when(
        () => mockMqttGateway.publishRaw(resetTopic, ''),
      ).thenAnswer((_) async {});

      await dataSource.resetDeviceWifi(resetTopic);

      verify(() => mockMqttGateway.publishRaw(resetTopic, '')).called(1);
    });
  });

  group('unlinkFlowFromDevice', () {
    test(
      'calls DELETE /devices/{id}/flow and returns response message',
      () async {
        when(() => mockDio.delete('/devices/device-1/flow')).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: '/devices/device-1/flow'),
            statusCode: 200,
            data: {'message': 'Device unlinked from flow successfully'},
          ),
        );

        final message = await dataSource.unlinkFlowFromDevice('device-1');

        expect(message, 'Device unlinked from flow successfully');
        verify(() => mockDio.delete('/devices/device-1/flow')).called(1);
      },
    );

    test('throws ServerException when DELETE /flow fails', () async {
      when(() => mockDio.delete('/devices/device-1/flow')).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/devices/device-1/flow'),
          response: Response(
            requestOptions: RequestOptions(path: '/devices/device-1/flow'),
            statusCode: 401,
            data: {'message': 'Unauthorized'},
          ),
        ),
      );

      expect(
        () => dataSource.unlinkFlowFromDevice('device-1'),
        throwsA(isA<ServerException>()),
      );
    });
  });
}
