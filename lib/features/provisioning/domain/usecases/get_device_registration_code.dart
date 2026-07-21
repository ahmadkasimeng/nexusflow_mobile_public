import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';

class GetDeviceRegistrationCode
    implements UseCase<DeviceRegistrationCode, NoParams> {
  final ProvisioningRepository repository;

  GetDeviceRegistrationCode(this.repository);

  @override
  Future<Either<Failure, DeviceRegistrationCode>> call(NoParams params) async {
    return await repository.getDeviceRegistrationCode();
  }
}
