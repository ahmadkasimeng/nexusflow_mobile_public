import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class UserLoginUseCase implements UseCase<User, UserLoginUseCaseParams> {
  final AuthRepository authRepository;

  UserLoginUseCase(this.authRepository);

  @override
  Future<Either<Failure, User>> call(UserLoginUseCaseParams params) async {
    return await authRepository.login(
      email: params.email,
      password: params.password,
    );
  }

  Future<Either<Failure, void>> cancelActiveLogin() =>
      authRepository.cancelActiveLogin();
}

class UserLoginUseCaseParams extends Equatable {
  final String email;
  final String password;

  const UserLoginUseCaseParams({required this.email, required this.password});

  @override
  List<Object?> get props => [email, password];

  @override
  String toString() {
    return 'UserLoginUseCaseParams('
        'hasEmail: ${email.isNotEmpty}, '
        'hasPassword: ${password.isNotEmpty}'
        ')';
  }
}
