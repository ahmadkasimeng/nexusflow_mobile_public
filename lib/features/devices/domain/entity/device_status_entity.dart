import 'package:equatable/equatable.dart';

class DeviceStatus extends Equatable {
  final String deviceId;
  final DateTime lastSeen;
  final bool isOnline;

  const DeviceStatus({
    required this.deviceId,
    required this.lastSeen,
    required this.isOnline,
  });

  @override
  List<Object?> get props => [deviceId, lastSeen, isOnline];
}
