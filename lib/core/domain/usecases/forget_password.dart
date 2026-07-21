import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class ForgotPasswordParams {
  final String email;
  ForgotPasswordParams({required this.email});
}

class ForgotPassword implements UseCase<void, ForgotPasswordParams> {
  final AuthRepository repository;

  ForgotPassword(this.repository);

  @override
  Future<Either<Failure, void>> call(ForgotPasswordParams params) {
    return repository.forgotPassword(params.email);
  }
}
