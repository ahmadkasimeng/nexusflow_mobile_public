class Failure {
  final String message;
  final StackTrace? stackTrace;

  Failure([this.message = 'An unexpected error occurred', this.stackTrace]);
}

class EmailNotVerifiedFailure extends Failure {
  EmailNotVerifiedFailure([
    super.message = 'Email not verified.',
    super.stackTrace,
  ]);
}
