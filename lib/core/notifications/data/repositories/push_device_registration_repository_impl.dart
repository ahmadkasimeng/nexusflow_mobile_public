import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/push_device_registration_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_device_registration_request_model.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_device_registration.dart';
import 'package:nexusflow_mobile/core/notifications/domain/repositories/push_device_registration_repository.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

class PushDeviceRegistrationRepositoryImpl
    implements PushDeviceRegistrationRepository {
  PushDeviceRegistrationRepositoryImpl(this._remoteDataSource);

  final PushDeviceRegistrationRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, void>> registerDevice(
    PushDeviceRegistration registration, {
    required PushDeviceRegistrationCancellation cancellation,
  }) async {
    if (cancellation.isCancelled) {
      return Left(Failure('Push device registration was cancelled'));
    }
    final cancelToken = CancelToken();
    final removeCancellationListener = cancellation.addListener(
      () => cancelToken.cancel('Authenticated session changed'),
    );
    try {
      await _remoteDataSource.registerDevice(
        PushDeviceRegistrationRequestModel.fromEntity(registration),
        cancelToken: cancelToken,
      );
      return const Right(null);
    } on PushDeviceRegistrationCancelledException {
      return Left(Failure('Push device registration was cancelled'));
    } on ServerException catch (error, stackTrace) {
      AppLogger.e(
        'Push device registration repository failure. '
        'statusCode=${error.statusCode}',
        stackTrace: stackTrace,
      );
      return Left(Failure(error.message));
    } catch (_, stackTrace) {
      AppLogger.e(
        'Unexpected push device registration repository failure.',
        stackTrace: stackTrace,
      );
      return Left(Failure('Failed to register notification device'));
    } finally {
      removeCancellationListener();
    }
  }
}
