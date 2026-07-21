class Device {
  final String id;
  final String name;
  final String macAddress;
  final String? activeFlowId;
  final String? status;
  final DateTime lastActiveAt;
  final String? resetWifiTopic;
  final String? deviceOnlineStatusTopic;
  final String? deviceMetricsTopic;
  final String? ownerId;
  final String? createdAt;
  final String? updatedAt;
  final int? internalVersion;

  final bool isOnline;
  final DateTime? lastSeen;

  const Device({
    required this.id,
    required this.name,
    required this.macAddress,
    required this.status,
    required this.lastActiveAt,
    this.resetWifiTopic,
    this.deviceOnlineStatusTopic,
    this.deviceMetricsTopic,
    this.activeFlowId,
    this.ownerId,
    this.createdAt,
    this.updatedAt,
    this.internalVersion,
    this.isOnline = false,
    this.lastSeen,
  });

  Device copyWith({
    String? id,
    String? name,
    String? macAddress,
    String? status,
    DateTime? lastActiveAt,
    String? resetWifiTopic,
    String? deviceOnlineStatusTopic,
    String? deviceMetricsTopic,
    Object? activeFlowId = _noChange,
    String? ownerId,
    String? createdAt,
    String? updatedAt,
    int? internalVersion,
    bool? isOnline,
    DateTime? lastSeen,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      macAddress: macAddress ?? this.macAddress,
      status: status ?? this.status,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      resetWifiTopic: resetWifiTopic ?? this.resetWifiTopic,
      deviceOnlineStatusTopic:
          deviceOnlineStatusTopic ?? this.deviceOnlineStatusTopic,
      deviceMetricsTopic: deviceMetricsTopic ?? this.deviceMetricsTopic,
      activeFlowId: identical(activeFlowId, _noChange)
          ? this.activeFlowId
          : activeFlowId as String?,
      ownerId: ownerId ?? this.ownerId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      internalVersion: internalVersion ?? this.internalVersion,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}

const Object _noChange = Object();
