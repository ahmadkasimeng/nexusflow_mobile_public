import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/home/presentation/cubit/home_overview_cubit.dart';
import 'package:nexusflow_mobile/features/home/presentation/pages/home_overview_page.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';

class MockFlowsRepository extends Mock implements FlowsRepository {}

class MockDeviceRepository extends Mock implements DeviceRepository {}

class MockNotificationHistoryRepository extends Mock
    implements NotificationHistoryRepository {}

class MockMqttConnectionManager extends Mock implements MqttConnectionManager {}

class TestHomeOverviewCubit extends HomeOverviewCubit {
  TestHomeOverviewCubit(HomeOverviewState state)
    : super(
        flowsRepository: MockFlowsRepository(),
        deviceRepository: MockDeviceRepository(),
        notificationHistoryRepository: MockNotificationHistoryRepository(),
      ) {
    emit(state);
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<void> markNotificationHandled(
    NotificationHistoryEntry notification,
  ) async {}
}

void main() {
  late MockMqttConnectionManager connectionManager;
  late MqttConnectionBloc mqttBloc;
  late HomeOverviewCubit homeCubit;

  setUp(() {
    connectionManager = MockMqttConnectionManager();
    when(
      () => connectionManager.lifecycleStream,
    ).thenAnswer((_) => const Stream<MqttLifecycleEvent>.empty());
    when(
      () => connectionManager.pauseReasonsStream,
    ).thenAnswer((_) => const Stream<Set<MqttPauseReason>>.empty());
    when(
      () => connectionManager.healthStream,
    ).thenAnswer((_) => const Stream<MqttConnectionHealth>.empty());
    when(() => connectionManager.pauseReasons).thenReturn(<MqttPauseReason>{});
    when(() => connectionManager.isReconnectPaused).thenReturn(false);
    when(() => connectionManager.isConnected).thenReturn(false);
    when(() => connectionManager.disconnect()).thenReturn(null);

    mqttBloc = MqttConnectionBloc(connectionManager: connectionManager);
    homeCubit = TestHomeOverviewCubit(_overviewState());
  });

  tearDown(() async {
    await homeCubit.close();
    await mqttBloc.close();
  });

  testWidgets('renders loaded home overview without layout exceptions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MultiBlocProvider(
          providers: [
            BlocProvider<HomeOverviewCubit>.value(value: homeCubit),
            BlocProvider<MqttConnectionBloc>.value(value: mqttBloc),
          ],
          child: const Scaffold(body: HomeOverviewView()),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('flows'), findsOneWidget);
    expect(find.text('Needs attention'), findsOneWidget);
  });
}

HomeOverviewState _overviewState() {
  final now = DateTime.utc(2026, 6, 30, 12);

  return HomeOverviewState(
    status: HomeOverviewStatus.loaded,
    flows: const [
      FlowMetadata(id: 'flow-1', name: 'Greenhouse Flow', userId: 'user-1'),
      FlowMetadata(id: 'flow-2', name: 'Pump Flow', userId: 'user-1'),
      FlowMetadata(id: 'flow-3', name: 'Tank Monitor', userId: 'user-1'),
    ],
    totalFlows: 5,
    devices: [
      Device(
        id: 'device-1',
        name: 'Greenhouse ESP32',
        macAddress: 'AA:BB:CC:DD:EE:01',
        status: 'active',
        lastActiveAt: now,
        activeFlowId: 'flow-1',
      ),
      Device(
        id: 'device-2',
        name: 'Pump ESP32',
        macAddress: 'AA:BB:CC:DD:EE:02',
        status: 'active',
        lastActiveAt: now.subtract(const Duration(minutes: 45)),
      ),
    ],
    totalDevices: 2,
    deviceStatuses: {
      'device-1': DeviceStatus(
        deviceId: 'device-1',
        lastSeen: now,
        isOnline: true,
      ),
      'device-2': DeviceStatus(
        deviceId: 'device-2',
        lastSeen: now.subtract(const Duration(minutes: 45)),
        isOnline: false,
      ),
    },
    notifications: [
      NotificationHistoryEntry(
        id: 'notification-1',
        title: 'Temperature threshold crossed',
        body: 'Greenhouse temperature is above the configured threshold.',
        severity: PushNotificationSeverity.warning,
        flowId: 'flow-1',
        incidentId: 'incident-1',
        sentAt: now.subtract(const Duration(minutes: 5)),
        data: const {
          'reading_key': 'temperature',
          'operator': '>',
          'value': '37',
          'threshold': '35',
        },
      ),
    ],
    pendingHandledNotificationIds: const {},
    lastUpdatedAt: now,
  );
}
