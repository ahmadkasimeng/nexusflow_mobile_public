import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/verification_remote_data_source.dart';
import 'package:nexusflow_mobile/features/auth/domain/repositories/verification_repository.dart';

class VerificationRepositoryImpl implements VerificationRepository {
  final VerificationRemoteDataSource dataSource;

  VerificationRepositoryImpl(this.dataSource);

  @override
  Future<Either<Failure, void>> verifyOtp(String email, String otp) async {
    try {
      await dataSource.verifyOtp(email, otp);
      return right(null);
    } on ServerException catch (e) {
      return left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> generateOtp(String email) async {
    try {
      await dataSource.generateOtp(email);
      return right(null);
    } on ServerException catch (e) {
      return left(Failure(e.message));
    }
  }
}
