sealed class NotificationHistoryEvent {
  const NotificationHistoryEvent();
}

final class NotificationHistoryStarted extends NotificationHistoryEvent {
  const NotificationHistoryStarted();
}

final class NotificationHistoryRefreshRequested
    extends NotificationHistoryEvent {
  const NotificationHistoryRefreshRequested();
}

final class NotificationHistoryLoadMoreRequested
    extends NotificationHistoryEvent {
  const NotificationHistoryLoadMoreRequested();
}

final class NotificationHistoryPollRequested extends NotificationHistoryEvent {
  const NotificationHistoryPollRequested();
}

final class NotificationHistoryHandledRequested
    extends NotificationHistoryEvent {
  const NotificationHistoryHandledRequested({
    required this.notificationId,
    required this.incidentId,
  });

  final String notificationId;
  final String? incidentId;
}

final class NotificationHistoryHighlightsCleared
    extends NotificationHistoryEvent {
  const NotificationHistoryHighlightsCleared();
}
