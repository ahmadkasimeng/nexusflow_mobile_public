import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/services/mqtt_service.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/publish_module_command.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/set_module_skip_logic.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/subscribe_module_data.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';

class MockIoTModulesRepository extends Mock implements IoTModulesRepository {}

class MockMqttConnectionBloc extends Mock implements MqttConnectionBloc {}

class MockMqttConnectionManager extends Mock implements MqttConnectionManager {}

void main() {
  late MockIoTModulesRepository repository;
  late MockMqttConnectionBloc mqttConnectionBloc;
  late MockMqttConnectionManager mqttConnectionManager;
  late StreamController<MqttConnectionState> mqttStateController;
  late bool mqttIsConnected;

  const sensor = IoTModule(
    id: 'sensor-1',
    name: 'Temperature sensor',
    topic: 'flow/sensors/temperature',
    moduleType: IoTEntityPeripheral.sensor,
    entityType: IoTEntityType.dht22,
  );

  setUp(() {
    repository = MockIoTModulesRepository();
    mqttConnectionBloc = MockMqttConnectionBloc();
    mqttConnectionManager = MockMqttConnectionManager();
    mqttStateController = StreamController<MqttConnectionState>.broadcast();
    mqttIsConnected = false;

    when(
      () => mqttConnectionBloc.stream,
    ).thenAnswer((_) => mqttStateController.stream);
    when(() => mqttConnectionBloc.state).thenReturn(const MqttDisconnected());
    when(
      () => mqttConnectionManager.isConnected,
    ).thenAnswer((_) => mqttIsConnected);
    when(
      () => mqttConnectionManager.ensureConnected(),
    ).thenAnswer((_) async => MqttConnectResult.failed);
    when(
      () => repository.getModules('flow-1'),
    ).thenAnswer((_) async => const Right([sensor]));
    when(
      () => repository.subscribeToModuleData(any()),
    ).thenAnswer((_) => const Stream.empty());
  });

  tearDown(() async {
    await mqttStateController.close();
  });

  IoTModulesBloc buildBloc() {
    return IoTModulesBloc(
      repository: repository,
      mqttConnectionBloc: mqttConnectionBloc,
      mqttConnectionManager: mqttConnectionManager,
      subscribeModuleData: SubscribeModuleData(repository),
      publishModuleCommand: PublishModuleCommand(repository),
      setModuleSkipLogic: SetModuleSkipLogic(repository),
    );
  }

  blocTest<IoTModulesBloc, IoTModulesState>(
    'loads REST modules when MQTT is unavailable',
    build: buildBloc,
    act: (bloc) => bloc.add(LoadIoTModules('flow-1')),
    expect: () => [
      isA<IoTModuleLoading>(),
      isA<IoTModulesLoaded>().having(
        (state) => state.modules,
        'modules',
        const [sensor],
      ),
    ],
    verify: (_) {
      verify(() => repository.getModules('flow-1')).called(1);
      verifyNever(() => repository.subscribeToModuleData(any()));
    },
  );

  blocTest<IoTModulesBloc, IoTModulesState>(
    'subscribes to loaded module topics after MQTT connects later',
    build: buildBloc,
    act: (bloc) async {
      bloc.add(LoadIoTModules('flow-1'));
      await bloc.stream.firstWhere((state) => state is IoTModulesLoaded);

      mqttIsConnected = true;
      mqttStateController.add(const MqttConnected());
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [isA<IoTModuleLoading>(), isA<IoTModulesLoaded>()],
    verify: (_) {
      verify(
        () => repository.subscribeToModuleData('flow/sensors/temperature'),
      ).called(1);
    },
  );

  blocTest<IoTModulesBloc, IoTModulesState>(
    'subscribes after REST load when MQTT connected before modules arrived',
    setUp: () {
      mqttIsConnected = true;
      when(
        () => mqttConnectionManager.ensureConnected(),
      ).thenAnswer((_) async => MqttConnectResult.success);
    },
    build: buildBloc,
    act: (bloc) => bloc.add(LoadIoTModules('flow-1')),
    expect: () => [isA<IoTModuleLoading>(), isA<IoTModulesLoaded>()],
    verify: (_) {
      verify(
        () => repository.subscribeToModuleData('flow/sensors/temperature'),
      ).called(1);
    },
  );
}
