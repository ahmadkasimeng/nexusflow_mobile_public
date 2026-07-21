import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/network/internet_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/network/no_internet_interceptor.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/esp32_provisioning_data_source_impl.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/provisioning_backend_data_source_impl.dart';

void main() {
  group('ProvisioningBackendDataSourceImpl', () {
    test(
      'fetches and parses a registration code through backend Dio',
      () async {
        final adapter = _RecordingAdapter(
          (options) => _jsonResponse(options, 200, {
            'code': 'A1B2C3D4',
            'expiresAt': '2026-07-13T12:30:00.000Z',
            'expiresInMinutes': 10,
          }),
        );
        final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
          ..httpClientAdapter = adapter;
        final dataSource = ProvisioningBackendDataSourceImpl(dio);

        final result = await dataSource.getDeviceRegistrationCode();

        expect(result.code, 'A1B2C3D4');
        expect(result.expiresAt, DateTime.utc(2026, 7, 13, 12, 30));
        expect(result.expiresInMinutes, 10);
        expect(adapter.requests.single.uri.host, 'api.example.test');
        expect(adapter.requests.single.uri.path, '/devices/registration-code');
      },
    );
  });

  group('Esp32ProvisioningDataSourceImpl', () {
    test(
      'global offline policy cannot block the local ESP32 request',
      () async {
        final backendAdapter = _RecordingAdapter(
          (options) => _jsonResponse(options, 200, {
            'code': 'A1B2C3D4',
            'expiresAt': '2026-07-13T12:30:00.000Z',
            'expiresInMinutes': 10,
          }),
        );
        final backendDio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
          ..httpClientAdapter = backendAdapter;
        backendDio.interceptors.add(
          NoInternetInterceptor(connectivityMonitor: _OfflineMonitor()),
        );

        final localAdapter = _RecordingAdapter(
          (options) => _jsonResponse(options, 200, {'status': 'success'}),
        );
        final localDio = Dio(
          BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
        )..httpClientAdapter = localAdapter;

        final backendDataSource = ProvisioningBackendDataSourceImpl(backendDio);
        final localDataSource = Esp32ProvisioningDataSourceImpl(dio: localDio);

        await expectLater(
          backendDataSource.getDeviceRegistrationCode(),
          throwsA(isA<ServerException>()),
        );
        await localDataSource.provisionDevice(
          ssid: 'Home Wi-Fi',
          password: 'home-password',
          code: 'A1B2C3D4',
          espName: 'Kitchen ESP',
          backendUrl: 'https://api.example.test',
          mqttServer: 'mqtt.example.test',
          mqttPort: 8883,
          mqttUseTls: true,
        );

        expect(backendAdapter.requests, isEmpty);
        expect(localAdapter.requests, hasLength(1));
      },
    );

    test('posts the firmware payload to the isolated local endpoint', () async {
      final adapter = _RecordingAdapter(
        (options) => _jsonResponse(options, 200, {
          'status': 'success',
          'message': 'Saved. Restarting...',
        }),
      );
      final dio = Dio(
        BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
      )..httpClientAdapter = adapter;
      final dataSource = Esp32ProvisioningDataSourceImpl(dio: dio);

      await dataSource.provisionDevice(
        ssid: 'Home Wi-Fi',
        password: 'home-password',
        code: 'A1B2C3D4',
        espName: 'Kitchen ESP',
        backendUrl: 'https://api.example.test/',
        mqttServer: 'mqtt.example.test',
        mqttPort: 8883,
        mqttUseTls: true,
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.toString(), 'http://192.168.4.1/provision');
      expect(request.data, {
        'ssid': 'Home Wi-Fi',
        'password': 'home-password',
        'code': 'A1B2C3D4',
        'esp_name': 'Kitchen ESP',
        'backend_url': 'https://api.example.test',
        'mqtt_server': 'mqtt.example.test',
        'mqtt_port': 8883,
        'mqtt_use_tls': true,
      });
    });

    test('does not send backend security headers to the ESP32', () async {
      final adapter = _RecordingAdapter(
        (options) => _jsonResponse(options, 200, {'status': 'success'}),
      );
      final dio = Dio(
        BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
      )..httpClientAdapter = adapter;
      final dataSource = Esp32ProvisioningDataSourceImpl(dio: dio);

      await dataSource.provisionDevice(
        ssid: 'Home Wi-Fi',
        password: 'home-password',
        code: 'A1B2C3D4',
        espName: 'Kitchen ESP',
        backendUrl: 'https://api.example.test',
        mqttServer: 'mqtt.example.test',
        mqttPort: 8883,
        mqttUseTls: true,
      );

      final headers = adapter.requests.single.headers;
      expect(headers['Authorization'], isNull);
      expect(headers['authorization'], isNull);
      expect(headers['x-csrf-token'], isNull);
      expect(headers['Cookie'], isNull);
      expect(headers['cookie'], isNull);
    });

    test('surfaces a structured error returned by the firmware', () async {
      final adapter = _RecordingAdapter(
        (options) =>
            _jsonResponse(options, 400, {'error': 'SSID missing or empty'}),
      );
      final dio = Dio(
        BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
      )..httpClientAdapter = adapter;
      final dataSource = Esp32ProvisioningDataSourceImpl(dio: dio);

      expect(
        () => dataSource.provisionDevice(
          ssid: '',
          password: '',
          code: 'A1B2C3D4',
          espName: 'Kitchen ESP',
          backendUrl: 'https://api.example.test',
          mqttServer: 'mqtt.example.test',
          mqttPort: 8883,
          mqttUseTls: true,
        ),
        throwsA(
          isA<ServerException>().having(
            (error) => error.message,
            'message',
            'SSID missing or empty',
          ),
        ),
      );
    });

    test('rejects an insecure backend before contacting the device', () async {
      final adapter = _RecordingAdapter(
        (options) => _jsonResponse(options, 200, {'status': 'success'}),
      );
      final dio = Dio(
        BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
      )..httpClientAdapter = adapter;
      final dataSource = Esp32ProvisioningDataSourceImpl(dio: dio);

      await expectLater(
        dataSource.provisionDevice(
          ssid: 'Home Wi-Fi',
          password: 'home-password',
          code: 'A1B2C3D4',
          espName: 'Kitchen ESP',
          backendUrl: 'http://192.168.1.4:3000',
          mqttServer: 'mqtt.example.test',
          mqttPort: 8883,
          mqttUseTls: true,
        ),
        throwsA(
          isA<ServerException>().having(
            (error) => error.message,
            'message',
            contains('must use HTTPS'),
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    });

    test('rejects plaintext MQTT before contacting the device', () async {
      final adapter = _RecordingAdapter(
        (options) => _jsonResponse(options, 200, {'status': 'success'}),
      );
      final dio = Dio(
        BaseOptions(baseUrl: Esp32ProvisioningDataSourceImpl.defaultBaseUrl),
      )..httpClientAdapter = adapter;
      final dataSource = Esp32ProvisioningDataSourceImpl(dio: dio);

      await expectLater(
        dataSource.provisionDevice(
          ssid: 'Home Wi-Fi',
          password: 'home-password',
          code: 'A1B2C3D4',
          espName: 'Kitchen ESP',
          backendUrl: 'https://api.example.test',
          mqttServer: '192.168.1.4',
          mqttPort: 1883,
          mqttUseTls: false,
        ),
        throwsA(
          isA<ServerException>().having(
            (error) => error.message,
            'message',
            contains('MQTT TLS is required'),
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    });
  });
}

class _OfflineMonitor extends InternetConnectivityMonitor {
  _OfflineMonitor() : super(probeHost: 'api.example.test', probePort: 443);

  @override
  InternetConnectivitySnapshot get snapshot =>
      const InternetConnectivitySnapshot(
        status: InternetConnectivityStatus.offline,
        hasTransport: true,
      );
}

ResponseBody _jsonResponse(
  RequestOptions options,
  int statusCode,
  Map<String, dynamic> body,
) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

typedef _ResponseFactory =
    FutureOr<ResponseBody> Function(RequestOptions options);

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._responseFactory);

  final _ResponseFactory _responseFactory;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _responseFactory(options);
  }

  @override
  void close({bool force = false}) {}
}
