part of 'home_overview_cubit.dart';

enum HomeOverviewStatus { initial, loading, loaded, refreshing, failure }

class HomeOverviewState {
  const HomeOverviewState({
    required this.status,
    required this.flows,
    required this.totalFlows,
    required this.devices,
    required this.totalDevices,
    required this.deviceStatuses,
    required this.notifications,
    required this.pendingHandledNotificationIds,
    required this.lastUpdatedAt,
    this.errorMessage,
    this.actionErrorMessage,
    this.actionErrorVersion = 0,
  });

  const HomeOverviewState.initial()
    : status = HomeOverviewStatus.initial,
      flows = const <FlowMetadata>[],
      totalFlows = 0,
      devices = const <Device>[],
      totalDevices = 0,
      deviceStatuses = const <String, DeviceStatus>{},
      notifications = const <NotificationHistoryEntry>[],
      pendingHandledNotificationIds = const <String>{},
      lastUpdatedAt = null,
      errorMessage = null,
      actionErrorMessage = null,
      actionErrorVersion = 0;

  final HomeOverviewStatus status;
  final List<FlowMetadata> flows;
  final int totalFlows;
  final List<Device> devices;
  final int totalDevices;
  final Map<String, DeviceStatus> deviceStatuses;
  final List<NotificationHistoryEntry> notifications;
  final Set<String> pendingHandledNotificationIds;
  final DateTime? lastUpdatedAt;
  final String? errorMessage;
  final String? actionErrorMessage;
  final int actionErrorVersion;

  bool get hasData =>
      flows.isNotEmpty || devices.isNotEmpty || notifications.isNotEmpty;

  bool get isBusy =>
      status == HomeOverviewStatus.loading ||
      status == HomeOverviewStatus.refreshing;

  List<NotificationHistoryEntry> get openNotifications => notifications
      .where((notification) => !notification.isHandled)
      .toList(growable: false);

  int get openNotificationCount => openNotifications.length;

  int get checkedDeviceCount => deviceStatuses.length;

  int get onlineCheckedDeviceCount =>
      deviceStatuses.values.where((status) => status.isOnline).length;

  int get offlineCheckedDeviceCount =>
      deviceStatuses.values.where((status) => !status.isOnline).length;

  List<Device> get offlineDevices => devices
      .where((device) {
        final status = deviceStatuses[device.id];
        return status != null && !status.isOnline;
      })
      .toList(growable: false);

  List<Device> get unlinkedDevices => devices
      .where(
        (device) =>
            device.activeFlowId == null || device.activeFlowId!.trim().isEmpty,
      )
      .toList(growable: false);

  bool get hasUncheckedDevices => totalDevices > checkedDeviceCount;

  bool isPendingHandled(NotificationHistoryEntry notification) {
    return pendingHandledNotificationIds.contains(notification.id);
  }

  FlowMetadata? flowById(String id) {
    for (final flow in flows) {
      if (flow.id == id) return flow;
    }
    return null;
  }

  HomeOverviewState copyWith({
    HomeOverviewStatus? status,
    List<FlowMetadata>? flows,
    int? totalFlows,
    List<Device>? devices,
    int? totalDevices,
    Map<String, DeviceStatus>? deviceStatuses,
    List<NotificationHistoryEntry>? notifications,
    Set<String>? pendingHandledNotificationIds,
    DateTime? lastUpdatedAt,
    Object? errorMessage = _noChange,
    Object? actionErrorMessage = _noChange,
    int? actionErrorVersion,
  }) {
    return HomeOverviewState(
      status: status ?? this.status,
      flows: flows ?? this.flows,
      totalFlows: totalFlows ?? this.totalFlows,
      devices: devices ?? this.devices,
      totalDevices: totalDevices ?? this.totalDevices,
      deviceStatuses: deviceStatuses ?? this.deviceStatuses,
      notifications: notifications ?? this.notifications,
      pendingHandledNotificationIds:
          pendingHandledNotificationIds ?? this.pendingHandledNotificationIds,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      errorMessage: identical(errorMessage, _noChange)
          ? this.errorMessage
          : errorMessage as String?,
      actionErrorMessage: identical(actionErrorMessage, _noChange)
          ? this.actionErrorMessage
          : actionErrorMessage as String?,
      actionErrorVersion: actionErrorVersion ?? this.actionErrorVersion,
    );
  }
}

const Object _noChange = Object();
