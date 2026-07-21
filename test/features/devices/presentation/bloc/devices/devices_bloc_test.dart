import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/delete_device.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/get_device_status.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/get_devices.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/link_flow_to_device.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/listen_device_online.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/reset_device_wifi.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/subscribe_device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/unlink_flow_from_device.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_bloc.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_events.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';

class MockGetDevices extends Mock implements GetDevices {}

class MockGetDeviceStatus extends Mock implements GetDeviceStatus {}

class MockSubscribeToDeviceStatus extends Mock
    implements SubscribeToDeviceStatus {}

class MockMqttConnectionBloc extends Mock implements MqttConnectionBloc {}

class MockSubscribeToDeviceMetrics extends Mock
    implements SubscribeToDeviceMetrics {}

class MockLinkFlowToDevice extends Mock implements LinkFlowToDevice {}

class MockUnlinkFlowFromDevice extends Mock implements UnlinkFlowFromDevice {}

class MockDeleteDevice extends Mock implements DeleteDevice {}

class MockResetDeviceWifi extends Mock implements ResetDeviceWifi {}

class FakeDeviceStatusParams extends Fake implements DeviceStatusParams {}

class FakeSubscribeParams extends Fake implements SubscribeParams {}

class FakeMetricsParams extends Fake implements MetricsParams {}

class FakeGetDevicesParams extends Fake implements GetDevicesParams {}

class FakeResetDeviceWifiParams extends Fake implements ResetDeviceWifiParams {}

class FakeLinkFlowParams extends Fake implements LinkFlowParams {}

class FakeUnlinkFlowParams extends Fake implements UnlinkFlowParams {}

void main() {
  late MockGetDevices mockGetDevices;
  late MockGetDeviceStatus mockGetDeviceStatus;
  late MockSubscribeToDeviceStatus mockSubscribeToDeviceStatus;
  late MockMqttConnectionBloc mockMqttConnectionBloc;
  late MockSubscribeToDeviceMetrics mockSubscribeToDeviceMetrics;
  late MockLinkFlowToDevice mockLinkFlowToDevice;
  late MockUnlinkFlowFromDevice mockUnlinkFlowFromDevice;
  late MockDeleteDevice mockDeleteDevice;
  late MockResetDeviceWifi mockResetDeviceWifi;

  final testTimestamp = DateTime.parse('2026-03-12T01:22:27.537Z');
  final testDevice = Device(
    id: 'device-1',
    name: 'ESP32',
    macAddress: 'AB:CD:EF:12:34:56',
    status: 'active',
    lastActiveAt: testTimestamp,
    resetWifiTopic: 'esp/AB:CD:EF:12:34:56/resetwifi',
    deviceOnlineStatusTopic: 'client/AB:CD:EF:12:34:56/online',
    deviceMetricsTopic: 'client/AB:CD:EF:12:34:56/metrics',
  );

  final testDevice2 = Device(
    id: 'device-2',
    name: 'ESP32 #2',
    macAddress: 'AA:BB:CC:11:22:33',
    status: 'active',
    lastActiveAt: testTimestamp,
    deviceOnlineStatusTopic: 'client/AA:BB:CC:11:22:33/online',
    deviceMetricsTopic: 'client/AA:BB:CC:11:22:33/metrics',
  );

  final testStatus = DeviceStatus(
    deviceId: 'device-1',
    isOnline: true,
    lastSeen: testTimestamp,
  );

  final testStatus2 = DeviceStatus(
    deviceId: 'device-2',
    isOnline: true,
    lastSeen: testTimestamp,
  );

  setUpAll(() {
    registerFallbackValue(FakeDeviceStatusParams());
    registerFallbackValue(FakeSubscribeParams());
    registerFallbackValue(FakeMetricsParams());
    registerFallbackValue(FakeGetDevicesParams());
    registerFallbackValue(FakeResetDeviceWifiParams());
    registerFallbackValue(FakeLinkFlowParams());
    registerFallbackValue(FakeUnlinkFlowParams());
  });

  setUp(() {
    mockGetDevices = MockGetDevices();
    mockGetDeviceStatus = MockGetDeviceStatus();
    mockSubscribeToDeviceStatus = MockSubscribeToDeviceStatus();
    mockMqttConnectionBloc = MockMqttConnectionBloc();
    mockSubscribeToDeviceMetrics = MockSubscribeToDeviceMetrics();
    mockLinkFlowToDevice = MockLinkFlowToDevice();
    mockUnlinkFlowFromDevice = MockUnlinkFlowFromDevice();
    mockDeleteDevice = MockDeleteDevice();
    mockResetDeviceWifi = MockResetDeviceWifi();

    when(
      () => mockMqttConnectionBloc.stream,
    ).thenAnswer((_) => const Stream<MqttConnectionState>.empty());
    when(
      () => mockMqttConnectionBloc.state,
    ).thenReturn(const MqttDisconnected());

    when(() => mockGetDevices(any())).thenAnswer((invocation) async {
      final params = invocation.positionalArguments.first as GetDevicesParams;
      if (params.page == 1) {
        return Right(
          PaginatedResult<Device>(
            data: [testDevice],
            total: 2,
            page: 1,
            limit: 10,
            totalPages: 2,
          ),
        );
      }

      return Right(
        PaginatedResult<Device>(
          data: [testDevice2],
          total: 2,
          page: 2,
          limit: 10,
          totalPages: 2,
        ),
      );
    });

    when(() => mockGetDeviceStatus(any())).thenAnswer((invocation) async {
      final params = invocation.positionalArguments.first as DeviceStatusParams;
      if (params.deviceId == testDevice.id) {
        return Right(testStatus);
      }
      return Right(testStatus2);
    });

    when(
      () => mockSubscribeToDeviceStatus(any()),
    ).thenAnswer((_) => const Stream.empty());
    when(
      () => mockSubscribeToDeviceMetrics(any()),
    ).thenAnswer((_) => const Stream.empty());
    when(
      () => mockResetDeviceWifi(any()),
    ).thenAnswer((_) async => const Right(null));
    when(
      () => mockUnlinkFlowFromDevice(any()),
    ).thenAnswer((_) async => const Right('Device unlinked successfully'));
  });

  DeviceBloc buildBloc() {
    return DeviceBloc(
      getDevices: mockGetDevices,
      getDeviceStatus: mockGetDeviceStatus,
      subscribeToDeviceStatus: mockSubscribeToDeviceStatus,
      mqttConnectionBloc: mockMqttConnectionBloc,
      subscribeToDeviceMetrics: mockSubscribeToDeviceMetrics,
      linkFlowToDevice: mockLinkFlowToDevice,
      unlinkFlowFromDevice: mockUnlinkFlowFromDevice,
      deleteDevice: mockDeleteDevice,
      resetDeviceWifi: mockResetDeviceWifi,
    );
  }

  blocTest<DeviceBloc, DeviceState>(
    'subscribes to status and metrics using API topics on initial load',
    build: () {
      when(
        () => mockMqttConnectionBloc.state,
      ).thenReturn(const MqttConnected());
      return buildBloc();
    },
    act: (bloc) => bloc.add(const LoadDevicesEvent()),
    expect: () => [isA<DeviceLoading>(), isA<DeviceLoaded>()],
    verify: (_) {
      verify(
        () => mockSubscribeToDeviceStatus(
          const SubscribeParams(
            deviceId: 'device-1',
            statusTopic: 'client/AB:CD:EF:12:34:56/online',
          ),
        ),
      ).called(1);

      final capturedMetricsParams =
          verify(
                () => mockSubscribeToDeviceMetrics(captureAny()),
              ).captured.single
              as MetricsParams;
      expect(capturedMetricsParams.macAddress, 'AB:CD:EF:12:34:56');
      expect(
        capturedMetricsParams.metricsTopic,
        'client/AB:CD:EF:12:34:56/metrics',
      );
    },
  );

  blocTest<DeviceBloc, DeviceState>(
    'load more appends next page without replacing previous items',
    build: buildBloc,
    seed: () => DeviceLoaded(
      devices: [testDevice],
      statusMap: {'device-1': testStatus},
      metricsMap: const <String, DeviceMetrics>{},
      query: '',
      page: 1,
      totalPages: 2,
      hasMore: true,
      isLoadingMore: false,
      loadMoreError: null,
    ),
    act: (bloc) => bloc.add(const LoadMoreDevicesEvent()),
    expect: () => [
      isA<DeviceLoaded>().having((s) => s.isLoadingMore, 'isLoadingMore', true),
      isA<DeviceLoaded>()
          .having((s) => s.devices.length, 'deviceCount', 2)
          .having((s) => s.page, 'page', 2)
          .having((s) => s.hasMore, 'hasMore', false),
    ],
  );

  blocTest<DeviceBloc, DeviceState>(
    'search dispatch resets to page 1 with server query',
    build: buildBloc,
    act: (bloc) => bloc.add(const SearchDevicesEvent(query: 'esp')),
    wait: const Duration(milliseconds: 350),
    verify: (_) {
      verify(
        () => mockGetDevices(
          const GetDevicesParams(page: 1, limit: 10, search: 'esp'),
        ),
      ).called(1);
    },
  );

  blocTest<DeviceBloc, DeviceState>(
    'link flow moves the flow off any previously linked device locally',
    build: () {
      when(() => mockLinkFlowToDevice(any())).thenAnswer(
        (_) async => Right(testDevice2.copyWith(activeFlowId: 'flow-1')),
      );
      return buildBloc();
    },
    seed: () => DeviceLoaded(
      devices: [
        testDevice.copyWith(activeFlowId: 'flow-1'),
        testDevice2,
      ],
      statusMap: {'device-1': testStatus, 'device-2': testStatus2},
      metricsMap: const <String, DeviceMetrics>{},
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
    ),
    act: (bloc) => bloc.add(
      const LinkFlowToDeviceEvent(
        deviceId: 'device-2',
        flowId: 'flow-1',
        flowName: 'Main flow',
      ),
    ),
    expect: () => [
      isA<DeviceLinkFlowInProgress>(),
      isA<DeviceLinkFlowSuccess>(),
      isA<DeviceLoaded>()
          .having((state) => state.devices[0].activeFlowId, 'old link', null)
          .having(
            (state) => state.devices[1].activeFlowId,
            'new link',
            'flow-1',
          ),
    ],
  );

  blocTest<DeviceBloc, DeviceState>(
    'unlink flow clears active flow locally for the selected device',
    build: buildBloc,
    seed: () => DeviceLoaded(
      devices: [
        testDevice.copyWith(activeFlowId: 'flow-1'),
        testDevice2.copyWith(activeFlowId: 'flow-2'),
      ],
      statusMap: {'device-1': testStatus, 'device-2': testStatus2},
      metricsMap: const <String, DeviceMetrics>{},
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
    ),
    act: (bloc) =>
        bloc.add(const UnlinkFlowFromDeviceEvent(deviceId: 'device-1')),
    expect: () => [
      isA<DeviceUnlinkFlowInProgress>(),
      isA<DeviceUnlinkFlowSuccess>(),
      isA<DeviceLoaded>()
          .having((state) => state.devices[0].activeFlowId, 'unlinked', null)
          .having(
            (state) => state.devices[1].activeFlowId,
            'other device link',
            'flow-2',
          ),
    ],
    verify: (_) {
      verify(
        () => mockUnlinkFlowFromDevice(
          const UnlinkFlowParams(deviceId: 'device-1'),
        ),
      ).called(1);
    },
  );

  blocTest<DeviceBloc, DeviceState>(
    'reset Wi-Fi uses backend-provided reset topic',
    build: buildBloc,
    seed: () => DeviceLoaded(
      devices: [testDevice],
      statusMap: {'device-1': testStatus},
      metricsMap: const <String, DeviceMetrics>{},
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
    ),
    act: (bloc) => bloc.add(
      const ResetDeviceWifiEvent(
        deviceId: 'device-1',
        resetWifiTopic: 'esp/AB:CD:EF:12:34:56/resetwifi',
      ),
    ),
    expect: () => [
      isA<DeviceResetWifiInProgress>(),
      isA<DeviceResetWifiSuccess>(),
      isA<DeviceLoaded>(),
    ],
    verify: (_) {
      verify(
        () => mockResetDeviceWifi(
          const ResetDeviceWifiParams(
            resetWifiTopic: 'esp/AB:CD:EF:12:34:56/resetwifi',
          ),
        ),
      ).called(1);
    },
  );

  blocTest<DeviceBloc, DeviceState>(
    'reset Wi-Fi emits failure when reset topic is unavailable',
    build: buildBloc,
    seed: () => DeviceLoaded(
      devices: [testDevice],
      statusMap: {'device-1': testStatus},
      metricsMap: const <String, DeviceMetrics>{},
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
    ),
    act: (bloc) => bloc.add(
      const ResetDeviceWifiEvent(deviceId: 'device-1', resetWifiTopic: '   '),
    ),
    expect: () => [
      isA<DeviceResetWifiFailure>().having(
        (state) => state.message,
        'message',
        'Reset Wi-Fi topic is unavailable for this device.',
      ),
      isA<DeviceLoaded>(),
    ],
    verify: (_) {
      verifyNever(() => mockResetDeviceWifi(any()));
    },
  );
}
