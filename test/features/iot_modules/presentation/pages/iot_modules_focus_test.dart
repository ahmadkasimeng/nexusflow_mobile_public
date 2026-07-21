import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/notifications/domain/facades/iot_module_notification_settings_facade.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/pages/iot_modules_screen.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class _MockIoTModulesBloc extends Mock implements IoTModulesBloc {}

class _MockNotificationSettingsFacade extends Mock
    implements IotModuleNotificationSettingsFacade {}

class _FakeAlertSettingsTarget extends Fake
    implements IotModuleAlertSettingsTarget {}

void main() {
  setUpAll(() {
    registerFallbackValue(LoadIoTModules('flow-1'));
    registerFallbackValue(_FakeAlertSettingsTarget());
  });

  setUp(() async {
    await serviceLocator.reset();
  });

  tearDown(() async {
    await serviceLocator.reset();
  });

  testWidgets('scrolls to and highlights the exact notification node', (
    tester,
  ) async {
    final modules = List<IoTModule>.generate(
      12,
      (index) => IoTModule(
        id: 'MQ2-Sensor',
        nodeId: 'node-$index',
        name: index == 10 ? 'Notification source sensor' : 'Sensor $index',
        moduleType: IoTEntityPeripheral.sensor,
        entityType: IoTEntityType.mq2Sensor,
      ),
    );
    final bloc = _MockIoTModulesBloc();
    final facade = _MockNotificationSettingsFacade();
    when(() => bloc.state).thenReturn(IoTModulesLoaded(modules));
    when(
      () => bloc.stream,
    ).thenAnswer((_) => const Stream<IoTModulesState>.empty());
    when(() => bloc.close()).thenAnswer((_) async {});
    when(() => facade.supports(any())).thenReturn(false);

    serviceLocator
      ..registerFactory<IoTModulesBloc>(() => bloc)
      ..registerSingleton<IotModuleNotificationSettingsFacade>(facade);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IoTModulesTab(
            flow: FlowMetadata(
              id: 'flow-1',
              name: 'Demo flow',
              userId: 'user-1',
            ),
            focusTarget: FlowFocusTarget(
              notificationId: 'notification-1',
              severity: PushNotificationSeverity.critical,
              nodeId: 'node-10',
              moduleId: 'MQ2-Sensor',
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.text('Notification source sensor'), findsOneWidget);
    expect(find.text('Critical alert source'), findsOneWidget);
    expect(find.text('Sensor 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
