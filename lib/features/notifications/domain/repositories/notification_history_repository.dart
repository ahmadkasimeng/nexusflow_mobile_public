import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_page.dart';

abstract interface class NotificationHistoryRepository {
  Future<Either<Failure, NotificationHistoryPage>> getHistory({
    required DateTime since,
    required int limit,
    required int page,
  });

  Future<Either<Failure, void>> markHandled(String notificationId);
}
