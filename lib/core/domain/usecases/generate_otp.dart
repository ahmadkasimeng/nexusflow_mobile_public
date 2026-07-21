import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/auth/domain/repositories/verification_repository.dart';

class GenerateOtpParams {
  final String email;

  GenerateOtpParams({required this.email});
}

class GenerateOtp implements UseCase<void, GenerateOtpParams> {
  final VerificationRepository repository;

  GenerateOtp(this.repository);

  @override
  Future<Either<Failure, void>> call(GenerateOtpParams params) {
    return repository.generateOtp(params.email);
  }
}
