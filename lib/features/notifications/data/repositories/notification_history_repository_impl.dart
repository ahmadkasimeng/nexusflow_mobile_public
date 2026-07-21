import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_page.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';

class NotificationHistoryRepositoryImpl
    implements NotificationHistoryRepository {
  const NotificationHistoryRepositoryImpl(this.remoteDataSource);

  final NotificationRemoteDataSource remoteDataSource;

  @override
  Future<Either<Failure, NotificationHistoryPage>> getHistory({
    required DateTime since,
    required int limit,
    required int page,
  }) async {
    try {
      final result = await remoteDataSource.getNotificationHistory(
        since: since,
        limit: limit,
        page: page,
      );
      return Right(
        NotificationHistoryPage(
          items: result.items
              .map(NotificationHistoryEntry.fromNotification)
              .toList(growable: false),
          page: result.page,
          limit: result.limit,
          hasMore: result.hasMore,
        ),
      );
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    }
  }

  @override
  Future<Either<Failure, void>> markHandled(String notificationId) async {
    try {
      await remoteDataSource.markHandled(notificationId);
      return const Right(null);
    } on ServerException catch (error) {
      return Left(Failure(error.message));
    }
  }
}
