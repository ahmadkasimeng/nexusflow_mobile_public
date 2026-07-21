import 'package:equatable/equatable.dart';

class DeviceRegistrationCode extends Equatable {
  final String code;
  final DateTime expiresAt;
  final int expiresInMinutes;

  const DeviceRegistrationCode({
    required this.code,
    required this.expiresAt,
    required this.expiresInMinutes,
  });

  bool get isExpired => DateTime.now().toUtc().isAfter(expiresAt.toUtc());

  @override
  List<Object?> get props => [code, expiresAt, expiresInMinutes];

  @override
  String toString() => 'DeviceRegistrationCode([REDACTED])';
}
