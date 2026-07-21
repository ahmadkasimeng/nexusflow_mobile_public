import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';

abstract class VerificationRepository {
  Future<Either<Failure, void>> verifyOtp(String email, String otp);
  Future<Either<Failure, void>> generateOtp(String email);
}
