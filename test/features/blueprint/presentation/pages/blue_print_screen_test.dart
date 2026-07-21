import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/repositories/flow_detailed_repository.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/usecases/get_flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/cubit/flow_detailed_cubit.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/pages/blue_print_screen.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

void main() {
  const flow = FlowMetadata(
    id: 'flow-1',
    name: 'Greenhouse Flow',
    userId: 'user-1',
  );

  setUp(() async {
    await serviceLocator.reset();
  });

  tearDown(() async {
    await serviceLocator.reset();
  });

  for (final config in _layoutConfigs) {
    testWidgets(
      'renders loaded blueprint without an inner scaffold at ${config.name}',
      (tester) async {
        final repository = _FakeFlowDetailedRepository.success(_detailedFlow);

        await _pumpBlueprint(
          tester,
          flow: flow,
          repository: repository,
          size: config.size,
          textScale: config.textScale,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Scaffold), findsNothing);
        expect(find.byTooltip('Refresh blueprint'), findsOneWidget);
        expect(find.byTooltip('Center canvas'), findsOneWidget);
      },
    );
  }

  testWidgets('refresh button reloads the blueprint without a scaffold', (
    tester,
  ) async {
    final repository = _FakeFlowDetailedRepository.success(_detailedFlow);

    await _pumpBlueprint(
      tester,
      flow: flow,
      repository: repository,
      size: const Size(393, 852),
      textScale: 1,
    );
    expect(repository.calls, 1);

    await tester.tap(find.byTooltip('Refresh blueprint'));
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(repository.calls, 2);
  });

  testWidgets('renders failure state on a narrow large-text screen', (
    tester,
  ) async {
    final repository = _FakeFlowDetailedRepository.failure(
      Failure('The detailed flow could not be loaded right now.'),
    );

    await _pumpBlueprint(
      tester,
      flow: flow,
      repository: repository,
      size: const Size(320, 568),
      textScale: 1.5,
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Scaffold), findsNothing);
    expect(find.text('Could not load this flow'), findsOneWidget);
    expect(find.byTooltip('Refresh blueprint'), findsOneWidget);
  });
}

Future<void> _pumpBlueprint(
  WidgetTester tester, {
  required FlowMetadata flow,
  required _FakeFlowDetailedRepository repository,
  required Size size,
  required double textScale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  serviceLocator.registerFactory<FlowDetailedCubit>(
    () => FlowDetailedCubit(GetFlowDetailed(repository)),
  );

  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: SizedBox.expand(child: IoTSchemaViewer(flow: flow)),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

const _layoutConfigs = [
  _LayoutConfig('narrow phone large text', Size(320, 640), 1.4),
  _LayoutConfig('standard phone', Size(393, 852), 1),
  _LayoutConfig('tablet large text', Size(800, 1200), 1.25),
];

final _detailedFlow = FlowDetailed(
  id: 'flow-1',
  name: 'Greenhouse Flow',
  userId: 'user-1',
  nodes: const [
    IoTNode(
      id: 'node-1',
      type: 'sensor',
      x: 40,
      y: 80,
      moduleId: 'DHT-Sensor-22',
      name: 'Temperature Sensor',
      ports: 'source',
      pinNumber: '4',
    ),
    IoTNode(
      id: 'node-2',
      type: 'actuator',
      x: 280,
      y: 80,
      moduleId: 'ESP32-gpio-output',
      name: 'Ventilation Fan',
      ports: 'target',
      pinNumber: '16',
    ),
  ],
  edges: const [
    FlowEdge(id: 'edge-1', source: 'node-1', target: 'node-2', animated: true),
  ],
  viewport: const FlowViewport(x: 0, y: 0, zoom: 1),
);

class _LayoutConfig {
  const _LayoutConfig(this.name, this.size, this.textScale);

  final String name;
  final Size size;
  final double textScale;
}

class _FakeFlowDetailedRepository implements FlowDetailedRepository {
  _FakeFlowDetailedRepository.success(FlowDetailed detailed)
    : _result = Right(detailed);

  _FakeFlowDetailedRepository.failure(Failure failure)
    : _result = Left(failure);

  final Either<Failure, FlowDetailed> _result;
  int calls = 0;

  @override
  Future<Either<Failure, FlowDetailed>> getFlowDetailed(String flowId) async {
    calls += 1;
    return _result;
  }
}
