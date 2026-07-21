import 'package:dartz/dartz.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';

abstract class UseCase<T, Params> {
  Future<Either<Failure, T>> call(Params params);
}

class NoParams {}
