import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_utils.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

part 'flows_state.dart';

class FlowsCubit extends Cubit<FlowsState> {
  final FlowsRepository _flowsRepository;
  Timer? _searchDebounce;
  bool _isEnsuringCatalog = false;
  int _loadInitialRequestId = 0;
  int _sessionEpoch = 0;
  String? _activeUserId;

  FlowsCubit(this._flowsRepository) : super(FlowsInitial());

  /// Scopes all cached flow data and pending work to one authenticated user.
  void activateUser(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      clearSession();
      return;
    }
    if (_activeUserId == normalizedUserId) return;

    _invalidateSessionState();
    _activeUserId = normalizedUserId;
  }

  /// Removes account-specific flow data and invalidates every in-flight load.
  void clearSession() {
    _activeUserId = null;
    _invalidateSessionState();
  }

  void _invalidateSessionState() {
    _sessionEpoch++;
    _loadInitialRequestId++;
    _searchDebounce?.cancel();
    _searchDebounce = null;
    _isEnsuringCatalog = false;
    if (!isClosed) emit(FlowsInitial());
  }

  Future<void> loadInitial([String query = '']) async {
    final sessionEpoch = _sessionEpoch;
    final requestId = ++_loadInitialRequestId;
    final normalizedQuery = _normalizeQuery(query);
    final previous = state is FlowsLoaded ? state as FlowsLoaded : null;
    emit(FlowsLoading());

    final result = await _flowsRepository.getFlowsPage(
      PaginationQuery(
        page: 1,
        limit: kDefaultPageSize,
        search: normalizedQuery.isEmpty ? null : normalizedQuery,
      ),
    );

    if (isClosed ||
        sessionEpoch != _sessionEpoch ||
        requestId != _loadInitialRequestId) {
      return;
    }

    result.fold((failure) => emit(FlowsError(failure.message)), (page) {
      final visibleFlows = page.data;

      final catalogFlows = normalizedQuery.isEmpty
          ? visibleFlows
          : previous?.catalogFlows ?? const <FlowMetadata>[];
      final catalogPage = normalizedQuery.isEmpty
          ? page.page
          : previous?.catalogPage ?? 0;
      final catalogTotalPages = normalizedQuery.isEmpty
          ? page.totalPages
          : previous?.catalogTotalPages ?? 0;

      emit(
        FlowsLoaded(
          catalogFlows: catalogFlows,
          visibleFlows: visibleFlows,
          query: normalizedQuery,
          page: page.page,
          totalPages: page.totalPages,
          hasMore: page.hasMore,
          isLoadingMore: false,
          loadMoreError: null,
          catalogPage: catalogPage,
          catalogTotalPages: catalogTotalPages,
          catalogHasMore: catalogPage < catalogTotalPages,
          notificationUpdatingFlowIds: const <String>{},
          notificationPreferenceErrorMessage: null,
          notificationPreferenceErrorVersion: 0,
        ),
      );
    });
  }

  Future<void> refresh() async {
    if (state is FlowsLoaded) {
      await loadInitial((state as FlowsLoaded).query);
      return;
    }
    await loadInitial();
  }

  Future<void> loadMore() async {
    if (state is! FlowsLoaded) return;
    final sessionEpoch = _sessionEpoch;
    final current = state as FlowsLoaded;
    if (!current.hasMore || current.isLoadingMore) return;

    emit(current.copyWith(isLoadingMore: true, loadMoreError: null));

    final result = await _flowsRepository.getFlowsPage(
      PaginationQuery(
        page: current.page + 1,
        limit: kDefaultPageSize,
        search: current.query.isEmpty ? null : current.query,
      ),
    );

    if (isClosed || sessionEpoch != _sessionEpoch || state is! FlowsLoaded) {
      return;
    }

    result.fold(
      (failure) => emit(
        current.copyWith(isLoadingMore: false, loadMoreError: failure.message),
      ),
      (page) {
        final visibleFlows = appendUniqueById<FlowMetadata>(
          existing: current.visibleFlows,
          incoming: page.data,
          idOf: (flow) => flow.id,
        );

        var catalogFlows = current.catalogFlows;
        var catalogPage = current.catalogPage;
        var catalogTotalPages = current.catalogTotalPages;

        if (current.query.isEmpty) {
          catalogFlows = appendUniqueById<FlowMetadata>(
            existing: current.catalogFlows,
            incoming: page.data,
            idOf: (flow) => flow.id,
          );
          catalogPage = page.page;
          catalogTotalPages = page.totalPages;
        }

        emit(
          current.copyWith(
            visibleFlows: visibleFlows,
            page: page.page,
            totalPages: page.totalPages,
            hasMore: page.hasMore,
            isLoadingMore: false,
            loadMoreError: null,
            catalogFlows: catalogFlows,
            catalogPage: catalogPage,
            catalogTotalPages: catalogTotalPages,
            catalogHasMore: catalogPage < catalogTotalPages,
            notificationUpdatingFlowIds: current.notificationUpdatingFlowIds,
          ),
        );
      },
    );
  }

  void onSearchChanged(String query) {
    final sessionEpoch = _sessionEpoch;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (sessionEpoch != _sessionEpoch || isClosed) return;
      loadInitial(query);
    });
  }

  Future<void> ensureCatalogCompleteForLinking() async {
    if (_isEnsuringCatalog) return;

    if (state is! FlowsLoaded) {
      await loadInitial();
    }

    if (state is! FlowsLoaded) return;
    if (!(state as FlowsLoaded).catalogHasMore) return;

    _isEnsuringCatalog = true;
    final sessionEpoch = _sessionEpoch;

    try {
      while (sessionEpoch == _sessionEpoch &&
          state is FlowsLoaded &&
          (state as FlowsLoaded).catalogHasMore) {
        final current = state as FlowsLoaded;
        final result = await _flowsRepository.getFlowsPage(
          PaginationQuery(
            page: current.catalogPage + 1,
            limit: kDefaultPageSize,
          ),
        );

        if (isClosed ||
            sessionEpoch != _sessionEpoch ||
            state is! FlowsLoaded) {
          return;
        }

        final latest = state as FlowsLoaded;

        final shouldStop = result.fold((_) => true, (page) {
          final catalogFlows = appendUniqueById<FlowMetadata>(
            existing: latest.catalogFlows,
            incoming: page.data,
            idOf: (flow) => flow.id,
          );

          final visibleFlows = latest.query.isEmpty
              ? appendUniqueById<FlowMetadata>(
                  existing: latest.visibleFlows,
                  incoming: page.data,
                  idOf: (flow) => flow.id,
                )
              : latest.visibleFlows;

          emit(
            latest.copyWith(
              catalogFlows: catalogFlows,
              catalogPage: page.page,
              catalogTotalPages: page.totalPages,
              catalogHasMore: page.page < page.totalPages,
              visibleFlows: visibleFlows,
              page: latest.query.isEmpty ? page.page : latest.page,
              totalPages: latest.query.isEmpty
                  ? page.totalPages
                  : latest.totalPages,
              hasMore: latest.query.isEmpty ? page.hasMore : latest.hasMore,
              notificationUpdatingFlowIds: latest.notificationUpdatingFlowIds,
            ),
          );
          return false;
        });

        if (shouldStop) break;
      }
    } finally {
      if (sessionEpoch == _sessionEpoch) {
        _isEnsuringCatalog = false;
      }
    }
  }

  String _normalizeQuery(String query) => query.trim();

  Future<void> toggleFlowNotifications(String flowId) async {
    if (state is! FlowsLoaded) return;
    final sessionEpoch = _sessionEpoch;
    final current = state as FlowsLoaded;

    if (current.notificationUpdatingFlowIds.contains(flowId)) {
      AppLogger.d('Flow notification toggle ignored: update already in flight');
      return;
    }

    final targetFlow = _findFlowById(current, flowId);

    if (targetFlow == null) {
      AppLogger.w('Flow notification toggle ignored: flow was not found');
      return;
    }

    final previousValue = targetFlow.isNotificationsEnabled;
    final nextValue = !previousValue;

    AppLogger.i('Applying optimistic flow notification toggle');

    final loadingSet = {...current.notificationUpdatingFlowIds, flowId};
    emit(
      current.copyWith(
        catalogFlows: _updateFlowNotifications(
          current.catalogFlows,
          flowId,
          nextValue,
        ),
        visibleFlows: _updateFlowNotifications(
          current.visibleFlows,
          flowId,
          nextValue,
        ),
        notificationUpdatingFlowIds: loadingSet,
      ),
    );

    final result = await _flowsRepository.updateFlowNotificationPreference(
      flowId: flowId,
      notificationsEnabled: nextValue,
    );

    if (sessionEpoch != _sessionEpoch || state is! FlowsLoaded) return;
    final latest = state as FlowsLoaded;
    final settledSet = {...latest.notificationUpdatingFlowIds}..remove(flowId);

    result.fold(
      (failure) {
        AppLogger.e('Flow notification toggle failed; reverting local state');
        emit(
          latest.copyWith(
            catalogFlows: _updateFlowNotifications(
              latest.catalogFlows,
              flowId,
              previousValue,
            ),
            visibleFlows: _updateFlowNotifications(
              latest.visibleFlows,
              flowId,
              previousValue,
            ),
            notificationUpdatingFlowIds: settledSet,
            notificationPreferenceErrorMessage: failure.message,
            notificationPreferenceErrorVersion:
                latest.notificationPreferenceErrorVersion + 1,
          ),
        );
      },
      (_) {
        AppLogger.i('Flow notification toggle succeeded');
        emit(latest.copyWith(notificationUpdatingFlowIds: settledSet));
      },
    );
  }

  List<FlowMetadata> _updateFlowNotifications(
    List<FlowMetadata> flows,
    String flowId,
    bool isEnabled,
  ) {
    return flows
        .map(
          (flow) => flow.id == flowId
              ? FlowMetadata(
                  id: flow.id,
                  name: flow.name,
                  userId: flow.userId,
                  isNotificationsEnabled: isEnabled,
                )
              : flow,
        )
        .toList(growable: false);
  }

  FlowMetadata? _findFlowById(FlowsLoaded state, String flowId) {
    for (final flow in state.catalogFlows) {
      if (flow.id == flowId) return flow;
    }
    for (final flow in state.visibleFlows) {
      if (flow.id == flowId) return flow;
    }
    return null;
  }

  @override
  Future<void> close() {
    _searchDebounce?.cancel();
    return super.close();
  }

  @Deprecated('Use loadInitial instead.')
  Future<void> getFlows() => loadInitial();

  @Deprecated('Use onSearchChanged instead.')
  void searchFlows(String query) {
    onSearchChanged(query);
  }
}
