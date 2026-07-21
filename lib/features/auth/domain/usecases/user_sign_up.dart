import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';
import 'package:nexusflow_mobile/core/domain/repositories/auth_repository.dart';

class UserSignUpUseCase implements UseCase<User, UserSignUpUseCaseParams> {
  final AuthRepository authRepository;

  UserSignUpUseCase(this.authRepository);

  @override
  Future<Either<Failure, User>> call(UserSignUpUseCaseParams params) async {
    return await authRepository.signUp(
      name: params.name,
      email: params.email,
      password: params.password,
    );
  }
}

class UserSignUpUseCaseParams extends Equatable {
  final String name;
  final String email;
  final String password;

  const UserSignUpUseCaseParams({
    required this.name,
    required this.email,
    required this.password,
  });

  @override
  List<Object?> get props => [name, email, password];

  @override
  String toString() {
    return 'UserSignUpUseCaseParams('
        'hasName: ${name.isNotEmpty}, '
        'hasEmail: ${email.isNotEmpty}, '
        'hasPassword: ${password.isNotEmpty}'
        ')';
  }
}
