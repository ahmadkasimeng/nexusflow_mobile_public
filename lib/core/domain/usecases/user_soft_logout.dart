import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';

class UserSoftLogoutUseCase implements UseCase<void, NoParams> {
  UserSoftLogoutUseCase(this._authRepository);

  final AuthRepository _authRepository;

  @override
  Future<Either<Failure, void>> call(NoParams params) {
    return _authRepository.softLogout();
  }
}
