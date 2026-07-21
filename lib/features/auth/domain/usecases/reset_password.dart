import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class ResetPasswordUseCase
    implements UseCase<void, ResetPasswordUseCaseParams> {
  final AuthRepository authRepository;

  ResetPasswordUseCase(this.authRepository);

  @override
  Future<Either<Failure, void>> call(ResetPasswordUseCaseParams params) async {
    return await authRepository.resetPassword(
      email: params.email,
      otp: params.otp,
      newPassword: params.newPassword,
    );
  }
}

class ResetPasswordUseCaseParams extends Equatable {
  final String email;
  final String otp;
  final String newPassword;

  const ResetPasswordUseCaseParams({
    required this.email,
    required this.otp,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [email, otp, newPassword];

  @override
  String toString() {
    return 'ResetPasswordUseCaseParams('
        'hasEmail: ${email.isNotEmpty}, '
        'hasOtp: ${otp.isNotEmpty}, '
        'hasNewPassword: ${newPassword.isNotEmpty}'
        ')';
  }
}
