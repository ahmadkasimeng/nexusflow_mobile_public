import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';

sealed class NotificationHistoryState {
  const NotificationHistoryState();
}

final class NotificationHistoryInitial extends NotificationHistoryState {
  const NotificationHistoryInitial();
}

final class NotificationHistoryLoading extends NotificationHistoryState {
  const NotificationHistoryLoading();
}

final class NotificationHistoryError extends NotificationHistoryState {
  const NotificationHistoryError({required this.message});

  final String message;
}

final class NotificationHistoryLoaded extends NotificationHistoryState {
  const NotificationHistoryLoaded({
    required this.notifications,
    required this.page,
    required this.limit,
    required this.hasMore,
    required this.isRefreshing,
    required this.isLoadingMore,
    required this.pendingHandledIncidentIds,
    required this.pendingHandledNotificationIds,
    required this.newNotificationIds,
    required this.lastUpdatedAt,
    this.loadMoreError,
    this.actionErrorMessage,
    this.actionErrorVersion = 0,
  });

  final List<NotificationHistoryEntry> notifications;
  final int page;
  final int limit;
  final bool hasMore;
  final bool isRefreshing;
  final bool isLoadingMore;
  final Set<String> pendingHandledIncidentIds;
  final Set<String> pendingHandledNotificationIds;
  final Set<String> newNotificationIds;
  final DateTime? lastUpdatedAt;
  final String? loadMoreError;
  final String? actionErrorMessage;
  final int actionErrorVersion;

  bool isPendingHandled(NotificationHistoryEntry notification) {
    final incidentId = notification.incidentId;
    if (incidentId != null && incidentId.trim().isNotEmpty) {
      return pendingHandledIncidentIds.contains(incidentId);
    }
    return pendingHandledNotificationIds.contains(notification.id);
  }

  NotificationHistoryLoaded copyWith({
    List<NotificationHistoryEntry>? notifications,
    int? page,
    int? limit,
    bool? hasMore,
    bool? isRefreshing,
    bool? isLoadingMore,
    Set<String>? pendingHandledIncidentIds,
    Set<String>? pendingHandledNotificationIds,
    Set<String>? newNotificationIds,
    DateTime? lastUpdatedAt,
    Object? loadMoreError = _noChange,
    Object? actionErrorMessage = _noChange,
    int? actionErrorVersion,
  }) {
    return NotificationHistoryLoaded(
      notifications: notifications ?? this.notifications,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      hasMore: hasMore ?? this.hasMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      pendingHandledIncidentIds:
          pendingHandledIncidentIds ?? this.pendingHandledIncidentIds,
      pendingHandledNotificationIds:
          pendingHandledNotificationIds ?? this.pendingHandledNotificationIds,
      newNotificationIds: newNotificationIds ?? this.newNotificationIds,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      loadMoreError: identical(loadMoreError, _noChange)
          ? this.loadMoreError
          : loadMoreError as String?,
      actionErrorMessage: identical(actionErrorMessage, _noChange)
          ? this.actionErrorMessage
          : actionErrorMessage as String?,
      actionErrorVersion: actionErrorVersion ?? this.actionErrorVersion,
    );
  }
}

const Object _noChange = Object();
