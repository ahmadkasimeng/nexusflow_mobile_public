import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';

class MockFlowsRepository extends Mock implements FlowsRepository {}

class FakePaginationQuery extends Fake implements PaginationQuery {}

void main() {
  late MockFlowsRepository mockRepository;

  const flow1 = FlowMetadata(id: 'f1', name: 'Flow 1', userId: 'u1');
  const flow2 = FlowMetadata(id: 'f2', name: 'Flow 2', userId: 'u1');

  setUpAll(() {
    registerFallbackValue(FakePaginationQuery());
  });

  setUp(() {
    mockRepository = MockFlowsRepository();
  });

  FlowsCubit buildCubit() => FlowsCubit(mockRepository);

  blocTest<FlowsCubit, FlowsState>(
    'loadInitial emits loading then first paged state',
    build: buildCubit,
    setUp: () {
      when(() => mockRepository.getFlowsPage(any())).thenAnswer(
        (_) async => const Right(
          PaginatedResult<FlowMetadata>(
            data: [flow1],
            total: 2,
            page: 1,
            limit: 10,
            totalPages: 2,
          ),
        ),
      );
    },
    act: (cubit) => cubit.loadInitial(),
    expect: () => [
      isA<FlowsLoading>(),
      isA<FlowsLoaded>()
          .having((s) => s.visibleFlows.length, 'visibleCount', 1)
          .having((s) => s.page, 'page', 1)
          .having((s) => s.hasMore, 'hasMore', true),
    ],
  );

  blocTest<FlowsCubit, FlowsState>(
    'loadMore appends unique items and updates metadata',
    build: buildCubit,
    setUp: () {
      when(() => mockRepository.getFlowsPage(any())).thenAnswer((
        invocation,
      ) async {
        final query = invocation.positionalArguments.first as PaginationQuery;
        if (query.page == 2) {
          return const Right(
            PaginatedResult<FlowMetadata>(
              data: [flow1, flow2],
              total: 2,
              page: 2,
              limit: 10,
              totalPages: 2,
            ),
          );
        }
        return Left(Failure('unexpected page'));
      });
    },
    seed: () => const FlowsLoaded(
      catalogFlows: [flow1],
      visibleFlows: [flow1],
      query: '',
      page: 1,
      totalPages: 2,
      hasMore: true,
      isLoadingMore: false,
      loadMoreError: null,
      catalogPage: 1,
      catalogTotalPages: 2,
      catalogHasMore: true,
      notificationUpdatingFlowIds: {},
    ),
    act: (cubit) => cubit.loadMore(),
    expect: () => [
      isA<FlowsLoaded>().having((s) => s.isLoadingMore, 'loadingMore', true),
      isA<FlowsLoaded>()
          .having((s) => s.visibleFlows.length, 'visibleCount', 2)
          .having((s) => s.catalogFlows.length, 'catalogCount', 2)
          .having((s) => s.page, 'page', 2)
          .having((s) => s.hasMore, 'hasMore', false),
    ],
  );

  blocTest<FlowsCubit, FlowsState>(
    'onSearchChanged triggers debounced server query',
    build: buildCubit,
    setUp: () {
      when(() => mockRepository.getFlowsPage(any())).thenAnswer(
        (_) async => const Right(
          PaginatedResult<FlowMetadata>(
            data: [flow1],
            total: 1,
            page: 1,
            limit: 10,
            totalPages: 1,
          ),
        ),
      );
    },
    act: (cubit) => cubit.onSearchChanged('abc'),
    wait: const Duration(milliseconds: 350),
    verify: (_) {
      final capturedQuery =
          verify(
                () => mockRepository.getFlowsPage(captureAny()),
              ).captured.single
              as PaginationQuery;
      expect(capturedQuery.page, 1);
      expect(capturedQuery.limit, 10);
      expect(capturedQuery.search, 'abc');
    },
  );

  blocTest<FlowsCubit, FlowsState>(
    'toggleFlowNotifications does optimistic update then settles loading flag on success',
    build: buildCubit,
    setUp: () {
      when(
        () => mockRepository.updateFlowNotificationPreference(
          flowId: 'f1',
          notificationsEnabled: false,
        ),
      ).thenAnswer((_) async => const Right(null));
    },
    seed: () => const FlowsLoaded(
      catalogFlows: [flow1],
      visibleFlows: [flow1],
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
      catalogPage: 1,
      catalogTotalPages: 1,
      catalogHasMore: false,
      notificationUpdatingFlowIds: {},
    ),
    act: (cubit) => cubit.toggleFlowNotifications('f1'),
    expect: () => [
      isA<FlowsLoaded>()
          .having(
            (s) => s.notificationUpdatingFlowIds.contains('f1'),
            'loading contains f1',
            true,
          )
          .having(
            (s) => s.visibleFlows.first.isNotificationsEnabled,
            'optimistic notifications flag',
            false,
          ),
      isA<FlowsLoaded>()
          .having(
            (s) => s.notificationUpdatingFlowIds.isEmpty,
            'loading empty',
            true,
          )
          .having(
            (s) => s.visibleFlows.first.isNotificationsEnabled,
            'final notifications flag',
            false,
          ),
    ],
  );

  blocTest<FlowsCubit, FlowsState>(
    'toggleFlowNotifications reverts on failure',
    build: buildCubit,
    setUp: () {
      when(
        () => mockRepository.updateFlowNotificationPreference(
          flowId: 'f1',
          notificationsEnabled: false,
        ),
      ).thenAnswer((_) async => Left(Failure('boom')));
    },
    seed: () => const FlowsLoaded(
      catalogFlows: [flow1],
      visibleFlows: [flow1],
      query: '',
      page: 1,
      totalPages: 1,
      hasMore: false,
      isLoadingMore: false,
      loadMoreError: null,
      catalogPage: 1,
      catalogTotalPages: 1,
      catalogHasMore: false,
      notificationUpdatingFlowIds: {},
    ),
    act: (cubit) => cubit.toggleFlowNotifications('f1'),
    expect: () => [
      isA<FlowsLoaded>().having(
        (s) => s.visibleFlows.first.isNotificationsEnabled,
        'optimistic notifications flag',
        false,
      ),
      isA<FlowsLoaded>()
          .having(
            (s) => s.notificationUpdatingFlowIds.isEmpty,
            'loading empty',
            true,
          )
          .having(
            (s) => s.visibleFlows.first.isNotificationsEnabled,
            'reverted notifications flag',
            true,
          ),
    ],
  );

  test('activating a different user clears the cached flow catalog', () async {
    when(() => mockRepository.getFlowsPage(any())).thenAnswer(
      (_) async => const Right(
        PaginatedResult<FlowMetadata>(
          data: [flow1],
          total: 1,
          page: 1,
          limit: 10,
          totalPages: 1,
        ),
      ),
    );
    final cubit = buildCubit();
    addTearDown(cubit.close);

    cubit.activateUser('user-a');
    await cubit.loadInitial();
    expect(cubit.state, isA<FlowsLoaded>());

    cubit.activateUser('user-b');

    expect(cubit.state, isA<FlowsInitial>());
  });

  test('a pre-logout load-more response cannot restore old flows', () async {
    final loadMoreStarted = Completer<void>();
    final loadMoreResult =
        Completer<Either<Failure, PaginatedResult<FlowMetadata>>>();
    when(() => mockRepository.getFlowsPage(any())).thenAnswer((invocation) {
      final query = invocation.positionalArguments.first as PaginationQuery;
      if (query.page == 1) {
        return Future.value(
          const Right(
            PaginatedResult<FlowMetadata>(
              data: [flow1],
              total: 2,
              page: 1,
              limit: 10,
              totalPages: 2,
            ),
          ),
        );
      }
      loadMoreStarted.complete();
      return loadMoreResult.future;
    });
    final cubit = buildCubit();
    addTearDown(cubit.close);
    cubit.activateUser('user-a');
    await cubit.loadInitial();

    final pendingLoad = cubit.loadMore();
    await loadMoreStarted.future;
    cubit.clearSession();
    cubit.activateUser('user-b');
    loadMoreResult.complete(
      const Right(
        PaginatedResult<FlowMetadata>(
          data: [flow2],
          total: 2,
          page: 2,
          limit: 10,
          totalPages: 2,
        ),
      ),
    );
    await pendingLoad;

    expect(cubit.state, isA<FlowsInitial>());
  });

  test('a pre-logout catalog response cannot populate the next user', () async {
    final catalogStarted = Completer<void>();
    final catalogResult =
        Completer<Either<Failure, PaginatedResult<FlowMetadata>>>();
    when(() => mockRepository.getFlowsPage(any())).thenAnswer((invocation) {
      final query = invocation.positionalArguments.first as PaginationQuery;
      if (query.page == 1) {
        return Future.value(
          const Right(
            PaginatedResult<FlowMetadata>(
              data: [flow1],
              total: 2,
              page: 1,
              limit: 10,
              totalPages: 2,
            ),
          ),
        );
      }
      catalogStarted.complete();
      return catalogResult.future;
    });
    final cubit = buildCubit();
    addTearDown(cubit.close);
    cubit.activateUser('user-a');
    await cubit.loadInitial();

    final pendingCatalog = cubit.ensureCatalogCompleteForLinking();
    await catalogStarted.future;
    cubit.clearSession();
    cubit.activateUser('user-b');
    catalogResult.complete(
      const Right(
        PaginatedResult<FlowMetadata>(
          data: [flow2],
          total: 2,
          page: 2,
          limit: 10,
          totalPages: 2,
        ),
      ),
    );
    await pendingCatalog;

    expect(cubit.state, isA<FlowsInitial>());
  });
}
