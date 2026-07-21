import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_device_registration.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';

abstract interface class PushDeviceRegistrationRepository {
  Future<Either<Failure, void>> registerDevice(
    PushDeviceRegistration registration, {
    required PushDeviceRegistrationCancellation cancellation,
  });
}
