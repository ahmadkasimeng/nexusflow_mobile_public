import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_page.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';

class GetNotificationHistory
    implements UseCase<NotificationHistoryPage, GetNotificationHistoryParams> {
  const GetNotificationHistory(this.repository);

  final NotificationHistoryRepository repository;

  @override
  Future<Either<Failure, NotificationHistoryPage>> call(
    GetNotificationHistoryParams params,
  ) {
    return repository.getHistory(
      since: params.since,
      limit: params.limit,
      page: params.page,
    );
  }
}

class GetNotificationHistoryParams extends Equatable {
  const GetNotificationHistoryParams({
    required this.since,
    required this.limit,
    required this.page,
  });

  final DateTime since;
  final int limit;
  final int page;

  @override
  List<Object?> get props => [since, limit, page];
}
