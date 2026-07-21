class ServerException implements Exception {
  final String message;
  final int? statusCode;

  ServerException(this.message, {this.statusCode});

  @override
  String toString() {
    return 'ServerException(statusCode: $statusCode, message: $message)';
  }
}

class EmailNotVerifiedException implements Exception {
  const EmailNotVerifiedException(this.email);
  final String email;
}
