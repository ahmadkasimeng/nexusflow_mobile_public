import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/iot_node.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/repositories/flow_detailed_repository.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/usecases/get_flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/cubit/flow_detailed_cubit.dart';
import 'package:nexusflow_mobile/features/flow_workspace/presentation/pages/flow_workspace.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class MockIoTModulesBloc extends Mock implements IoTModulesBloc {}

void main() {
  const flow = FlowMetadata(id: 'flow-1', name: 'MainFlow', userId: 'user-1');

  setUpAll(() {
    registerFallbackValue(LoadIoTModules('flow-1'));
  });

  setUp(() async {
    await serviceLocator.reset();
  });

  tearDown(() async {
    await serviceLocator.reset();
  });

  for (final config in _layoutConfigs) {
    testWidgets(
      'renders shell body breadcrumb without a scaffold at ${config.name}',
      (tester) async {
        final flowsCubit = _TestFlowsCubit(flow);
        addTearDown(flowsCubit.close);

        await _pumpWorkspaceRoute(
          tester,
          flowsCubit: flowsCubit,
          flow: flow,
          size: config.size,
          textScale: config.textScale,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Scaffold), findsNothing);
        expect(find.byIcon(Icons.device_hub_outlined), findsOneWidget);
        expect(find.text('Flows'), findsOneWidget);
        expect(find.text('MainFlow'), findsOneWidget);
        expect(find.text('Modules'), findsOneWidget);
        expect(find.text('Flow Blueprint'), findsOneWidget);
      },
    );
  }

  testWidgets('breadcrumb chip returns to the flows list route', (
    tester,
  ) async {
    final flowsCubit = _TestFlowsCubit(flow);
    addTearDown(flowsCubit.close);

    await _pumpWorkspaceRoute(
      tester,
      flowsCubit: flowsCubit,
      flow: flow,
      size: const Size(393, 852),
      textScale: 1,
    );

    await tester.tap(find.text('Flows'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Flows list marker'), findsOneWidget);
  });
}

Future<void> _pumpWorkspaceRoute(
  WidgetTester tester, {
  required _TestFlowsCubit flowsCubit,
  required FlowMetadata flow,
  required Size size,
  required double textScale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final modulesBloc = MockIoTModulesBloc();
  when(() => modulesBloc.state).thenReturn(IoTModulesLoaded(const []));
  when(
    () => modulesBloc.stream,
  ).thenAnswer((_) => const Stream<IoTModulesState>.empty());
  when(() => modulesBloc.close()).thenAnswer((_) async {});

  serviceLocator
    ..registerFactory<IoTModulesBloc>(() => modulesBloc)
    ..registerFactory<FlowDetailedCubit>(
      () => FlowDetailedCubit(
        GetFlowDetailed(_FakeFlowDetailedRepository(_emptyDetailedFlow(flow))),
      ),
    );

  final router = GoRouter(
    initialLocation: AppRoutes.flowDetail(flow.id),
    routes: [
      GoRoute(
        path: AppRoutes.flows,
        builder: (_, __) =>
            const Material(child: Center(child: Text('Flows list marker'))),
        routes: [
          GoRoute(
            path: ':flowId',
            name: 'flow-detail',
            builder: (_, state) => Material(
              child: FlowWorkspace(flowId: state.pathParameters['flowId']),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    BlocProvider<FlowsCubit>.value(
      value: flowsCubit,
      child: MaterialApp.router(
        builder: (context, child) {
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

const _layoutConfigs = [
  _LayoutConfig('narrow phone large text', Size(320, 640), 1.35),
  _LayoutConfig('standard phone', Size(393, 852), 1),
  _LayoutConfig('tablet large text', Size(800, 1200), 1.25),
];

class _LayoutConfig {
  const _LayoutConfig(this.name, this.size, this.textScale);

  final String name;
  final Size size;
  final double textScale;
}

class _TestFlowsCubit extends FlowsCubit {
  _TestFlowsCubit(FlowMetadata flow) : super(_FakeFlowsRepository()) {
    emit(
      FlowsLoaded(
        catalogFlows: [flow],
        visibleFlows: [flow],
        query: '',
        page: 1,
        totalPages: 1,
        hasMore: false,
        isLoadingMore: false,
        loadMoreError: null,
        catalogPage: 1,
        catalogTotalPages: 1,
        catalogHasMore: false,
        notificationUpdatingFlowIds: const {},
      ),
    );
  }
}

class _FakeFlowsRepository implements FlowsRepository {
  @override
  Future<Either<Failure, PaginatedResult<FlowMetadata>>> getFlowsPage(
    PaginationQuery query,
  ) async {
    return const Right(
      PaginatedResult(data: [], total: 0, page: 1, limit: 10, totalPages: 1),
    );
  }

  @override
  Future<Either<Failure, void>> updateFlowNotificationPreference({
    required String flowId,
    required bool notificationsEnabled,
  }) async {
    return const Right(null);
  }
}

class _FakeFlowDetailedRepository implements FlowDetailedRepository {
  const _FakeFlowDetailedRepository(this.detailed);

  final FlowDetailed detailed;

  @override
  Future<Either<Failure, FlowDetailed>> getFlowDetailed(String flowId) async {
    return Right(detailed);
  }
}

FlowDetailed _emptyDetailedFlow(FlowMetadata flow) {
  return FlowDetailed(
    id: flow.id,
    name: flow.name,
    userId: flow.userId,
    nodes: const <IoTNode>[],
    edges: const <FlowEdge>[],
    viewport: const FlowViewport(x: 0, y: 0, zoom: 1),
  );
}
