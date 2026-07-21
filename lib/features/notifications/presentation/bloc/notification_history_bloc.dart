import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_page.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/get_notification_history.dart';
import 'package:nexusflow_mobile/features/notifications/domain/usecases/mark_notification_handled.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_event.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/bloc/notification_history_state.dart';

class NotificationHistoryBloc
    extends Bloc<NotificationHistoryEvent, NotificationHistoryState> {
  NotificationHistoryBloc({
    required GetNotificationHistory getNotificationHistory,
    required MarkNotificationHandled markNotificationHandled,
    DateTime Function()? now,
    Duration pollInterval = defaultPollInterval,
    Duration historyWindow = defaultHistoryWindow,
    int pageSize = kDefaultPageSize,
  }) : _getNotificationHistory = getNotificationHistory,
       _markNotificationHandled = markNotificationHandled,
       _now = now ?? DateTime.now,
       _pollInterval = pollInterval,
       _historyWindow = historyWindow,
       _pageSize = pageSize,
       super(const NotificationHistoryInitial()) {
    on<NotificationHistoryStarted>(_onStarted);
    on<NotificationHistoryRefreshRequested>(_onRefreshRequested);
    on<NotificationHistoryLoadMoreRequested>(_onLoadMoreRequested);
    on<NotificationHistoryPollRequested>(_onPollRequested);
    on<NotificationHistoryHandledRequested>(_onHandledRequested);
    on<NotificationHistoryHighlightsCleared>(_onHighlightsCleared);
  }

  static const Duration defaultPollInterval = Duration(seconds: 10);
  static const Duration defaultHistoryWindow = Duration(days: 7);

  final GetNotificationHistory _getNotificationHistory;
  final MarkNotificationHandled _markNotificationHandled;
  final DateTime Function() _now;
  final Duration _pollInterval;
  final Duration _historyWindow;
  final int _pageSize;

  Timer? _pollTimer;
  NotificationHistoryLoaded? _latestLoadedState;

  Future<void> _onStarted(
    NotificationHistoryStarted event,
    Emitter<NotificationHistoryState> emit,
  ) async {
    _ensurePolling();

    final cached = _latestLoadedState;
    if (cached == null) {
      emit(const NotificationHistoryLoading());
    } else {
      _emitLoaded(
        emit,
        cached.copyWith(isRefreshing: true, newNotificationIds: const {}),
      );
    }

    final result = await _fetchPage(page: 1);
    result.fold(
      (failure) {
        if (cached == null) {
          emit(NotificationHistoryError(message: failure.message));
          return;
        }

        _emitLoaded(
          emit,
          cached.copyWith(
            isRefreshing: false,
            actionErrorMessage: failure.message,
            actionErrorVersion: cached.actionErrorVersion + 1,
          ),
        );
      },
      (page) {
        final loaded = NotificationHistoryLoaded(
          notifications: page.items,
          page: page.page,
          limit: page.limit,
          hasMore: page.hasMore,
          isRefreshing: false,
          isLoadingMore: false,
          pendingHandledIncidentIds: const <String>{},
          pendingHandledNotificationIds: const <String>{},
          newNotificationIds: const <String>{},
          lastUpdatedAt: _now().toUtc(),
        );
        _emitLoaded(emit, loaded);
      },
    );
  }

  Future<void> _onRefreshRequested(
    NotificationHistoryRefreshRequested event,
    Emitter<NotificationHistoryState> emit,
  ) async {
    final current = _currentLoaded;
    if (current == null) {
      add(const NotificationHistoryStarted());
      return;
    }

    _emitLoaded(
      emit,
      current.copyWith(
        isRefreshing: true,
        loadMoreError: null,
        newNotificationIds: const {},
      ),
    );

    final result = await _fetchPage(page: 1);
    result.fold(
      (failure) => _emitLoaded(
        emit,
        current.copyWith(
          isRefreshing: false,
          actionErrorMessage: failure.message,
          actionErrorVersion: current.actionErrorVersion + 1,
        ),
      ),
      (page) {
        final latest = _currentLoaded ?? current;
        _emitLoaded(
          emit,
          _mergeFirstPage(
            latest,
            page,
            isRefreshing: false,
            animateNewItems: false,
          ),
        );
      },
    );
  }

  Future<void> _onLoadMoreRequested(
    NotificationHistoryLoadMoreRequested event,
    Emitter<NotificationHistoryState> emit,
  ) async {
    final current = _currentLoaded;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
        current.loadMoreError != null) {
      return;
    }

    _emitLoaded(
      emit,
      current.copyWith(isLoadingMore: true, loadMoreError: null),
    );

    final result = await _fetchPage(page: current.page + 1);
    result.fold(
      (failure) => _emitLoaded(
        emit,
        current.copyWith(isLoadingMore: false, loadMoreError: failure.message),
      ),
      (page) {
        final latest = _currentLoaded ?? current;
        final merged = _mergeAndSort(
          existing: latest.notifications,
          incoming: page.items,
        );
        _emitLoaded(
          emit,
          latest.copyWith(
            notifications: merged,
            page: page.page,
            limit: page.limit,
            hasMore: page.hasMore,
            isLoadingMore: false,
            loadMoreError: null,
          ),
        );
      },
    );
  }

  Future<void> _onPollRequested(
    NotificationHistoryPollRequested event,
    Emitter<NotificationHistoryState> emit,
  ) async {
    final current = _currentLoaded;
    if (current == null || current.isRefreshing || current.isLoadingMore) {
      return;
    }

    final result = await _fetchPage(page: 1);
    result.fold(
      (failure) {
        AppLogger.w('Notification history polling failed');
      },
      (page) {
        final latest = _currentLoaded ?? current;
        _emitLoaded(
          emit,
          _mergeFirstPage(
            latest,
            page,
            isRefreshing: false,
            animateNewItems: true,
          ),
        );
      },
    );
  }

  Future<void> _onHandledRequested(
    NotificationHistoryHandledRequested event,
    Emitter<NotificationHistoryState> emit,
  ) async {
    final current = _currentLoaded;
    if (current == null) return;

    final incidentId = event.incidentId?.trim();
    final pendingIncidentIds = Set<String>.from(
      current.pendingHandledIncidentIds,
    );
    final pendingNotificationIds = Set<String>.from(
      current.pendingHandledNotificationIds,
    );

    if (incidentId != null && incidentId.isNotEmpty) {
      if (!pendingIncidentIds.add(incidentId)) return;
    } else {
      if (!pendingNotificationIds.add(event.notificationId)) return;
    }

    _emitLoaded(
      emit,
      current.copyWith(
        pendingHandledIncidentIds: pendingIncidentIds,
        pendingHandledNotificationIds: pendingNotificationIds,
        actionErrorMessage: null,
      ),
    );

    final handledResult = await _markNotificationHandled(
      MarkNotificationHandledParams(notificationId: event.notificationId),
    );

    if (handledResult.isLeft()) {
      final failure = handledResult.fold((failure) => failure, (_) => null);
      final latest = _currentLoaded ?? current;
      _emitLoaded(
        emit,
        latest.copyWith(
          pendingHandledIncidentIds: _removePendingIncident(
            latest.pendingHandledIncidentIds,
            incidentId,
          ),
          pendingHandledNotificationIds: _removePendingNotification(
            latest.pendingHandledNotificationIds,
            event.notificationId,
          ),
          actionErrorMessage: failure?.message ?? 'Failed to mark handled',
          actionErrorVersion: latest.actionErrorVersion + 1,
        ),
      );
      return;
    }

    final refreshResult = await _fetchPage(page: 1);
    refreshResult.fold(
      (failure) {
        final latest = _currentLoaded ?? current;
        _emitLoaded(
          emit,
          latest.copyWith(
            pendingHandledIncidentIds: _removePendingIncident(
              latest.pendingHandledIncidentIds,
              incidentId,
            ),
            pendingHandledNotificationIds: _removePendingNotification(
              latest.pendingHandledNotificationIds,
              event.notificationId,
            ),
            actionErrorMessage:
                'Handled, but refresh failed: ${failure.message}',
            actionErrorVersion: latest.actionErrorVersion + 1,
          ),
        );
      },
      (page) {
        final latest = _currentLoaded ?? current;
        final refreshed = _mergeFirstPage(
          latest,
          page,
          isRefreshing: false,
          animateNewItems: false,
        );
        final handledAt = _now().toUtc();
        final locallySettled = refreshed.notifications
            .map((notification) {
              final sameIncident =
                  incidentId != null &&
                  incidentId.isNotEmpty &&
                  notification.incidentId == incidentId;
              final sameNotification = notification.id == event.notificationId;
              if ((sameIncident || sameNotification) &&
                  !notification.isHandled) {
                return notification.copyWith(handledAt: handledAt);
              }
              return notification;
            })
            .toList(growable: false);

        _emitLoaded(
          emit,
          refreshed.copyWith(
            notifications: locallySettled,
            pendingHandledIncidentIds: _removePendingIncident(
              refreshed.pendingHandledIncidentIds,
              incidentId,
            ),
            pendingHandledNotificationIds: _removePendingNotification(
              refreshed.pendingHandledNotificationIds,
              event.notificationId,
            ),
          ),
        );
      },
    );
  }

  void _onHighlightsCleared(
    NotificationHistoryHighlightsCleared event,
    Emitter<NotificationHistoryState> emit,
  ) {
    final current = _currentLoaded;
    if (current == null || current.newNotificationIds.isEmpty) return;
    _emitLoaded(emit, current.copyWith(newNotificationIds: const <String>{}));
  }

  Future<Either<Failure, NotificationHistoryPage>> _fetchPage({
    required int page,
  }) {
    return _getNotificationHistory(
      GetNotificationHistoryParams(
        since: _now().toUtc().subtract(_historyWindow),
        limit: _pageSize,
        page: page,
      ),
    );
  }

  NotificationHistoryLoaded _mergeFirstPage(
    NotificationHistoryLoaded current,
    NotificationHistoryPage page, {
    required bool isRefreshing,
    required bool animateNewItems,
  }) {
    final existingIds = current.notifications
        .map((notification) => notification.id)
        .toSet();
    final newIds = animateNewItems
        ? page.items
              .where((notification) => !existingIds.contains(notification.id))
              .map((notification) => notification.id)
              .toSet()
        : const <String>{};
    final merged = _mergeAndSort(
      existing: current.notifications,
      incoming: page.items,
    );

    return current.copyWith(
      notifications: merged,
      limit: page.limit,
      hasMore: page.hasMore || current.hasMore,
      isRefreshing: isRefreshing,
      loadMoreError: null,
      newNotificationIds: newIds,
      lastUpdatedAt: _now().toUtc(),
    );
  }

  List<NotificationHistoryEntry> _mergeAndSort({
    required List<NotificationHistoryEntry> existing,
    required List<NotificationHistoryEntry> incoming,
  }) {
    final byId = <String, NotificationHistoryEntry>{
      for (final notification in existing) notification.id: notification,
    };
    for (final notification in incoming) {
      byId[notification.id] = notification;
    }

    final merged = byId.values.toList(growable: false);
    merged.sort(_compareNewestFirst);
    return merged;
  }

  int _compareNewestFirst(
    NotificationHistoryEntry left,
    NotificationHistoryEntry right,
  ) {
    final leftTime = left.occurredAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final rightTime =
        right.occurredAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return rightTime.compareTo(leftTime);
  }

  Set<String> _removePendingIncident(Set<String> values, String? incidentId) {
    if (incidentId == null || incidentId.isEmpty) return values;
    return {...values}..remove(incidentId);
  }

  Set<String> _removePendingNotification(
    Set<String> values,
    String notificationId,
  ) {
    return {...values}..remove(notificationId);
  }

  NotificationHistoryLoaded? get _currentLoaded {
    final current = state;
    if (current is NotificationHistoryLoaded) return current;
    return _latestLoadedState;
  }

  void _emitLoaded(
    Emitter<NotificationHistoryState> emit,
    NotificationHistoryLoaded loaded,
  ) {
    _latestLoadedState = loaded;
    emit(loaded);
  }

  void _ensurePolling() {
    _pollTimer ??= Timer.periodic(_pollInterval, (_) {
      if (!isClosed) add(const NotificationHistoryPollRequested());
    });
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    return super.close();
  }
}
