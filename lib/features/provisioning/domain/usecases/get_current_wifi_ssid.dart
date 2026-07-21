import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';

class GetCurrentWifiSSID implements UseCase<String?, NoParams> {
  final ProvisioningRepository repository;

  GetCurrentWifiSSID(this.repository);

  @override
  Future<Either<Failure, String?>> call(NoParams params) async {
    return await repository.getCurrentWifiSSID();
  }
}
