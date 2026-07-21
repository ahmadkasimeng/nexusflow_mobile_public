import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';

class NotificationHistoryPage {
  const NotificationHistoryPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.hasMore,
  });

  final List<NotificationHistoryEntry> items;
  final int page;
  final int limit;
  final bool hasMore;
}
