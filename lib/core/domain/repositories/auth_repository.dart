import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/domain/entities/user.dart';

/// Core-level contract for authentication and user session operations.
///
/// The **interface** lives in `core/` so that cross-cutting concerns
/// (e.g. [MqttConnectionBloc]) can depend on it without importing
/// `features/auth`.  The **implementation** stays in
/// `features/auth/data/repositories/auth_repository_impl.dart`.
abstract class AuthRepository {
  Future<Either<Failure, User>> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<Either<Failure, User>> login({
    required String email,
    required String password,
  });

  Future<Either<Failure, void>> cancelActiveLogin();

  Future<Either<Failure, User>> getCurrentUser();

  /// Cancels an in-flight session read without changing the active account.
  void cancelActiveSessionRead();

  Future<Either<Failure, void>> logout({String? deviceId});

  Future<Either<Failure, void>> softLogout();

  /// Refreshes and persists the access token only while the current session
  /// lease remains valid. Returns `null` when refresh fails or is invalidated.
  Future<String?> refreshAccessToken();

  Future<Either<Failure, void>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  });

  Future<Either<Failure, void>> forgotPassword(String email);
}
