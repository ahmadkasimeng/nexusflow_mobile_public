import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';

class MarkNotificationHandled
    implements UseCase<void, MarkNotificationHandledParams> {
  const MarkNotificationHandled(this.repository);

  final NotificationHistoryRepository repository;

  @override
  Future<Either<Failure, void>> call(MarkNotificationHandledParams params) {
    return repository.markHandled(params.notificationId);
  }
}

class MarkNotificationHandledParams extends Equatable {
  const MarkNotificationHandledParams({required this.notificationId});

  final String notificationId;

  @override
  List<Object?> get props => [notificationId];
}
