import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';

sealed class DeviceState {
  const DeviceState();
}

final class DeviceInitial extends DeviceState {
  const DeviceInitial();
}

final class DeviceLoading extends DeviceState {
  const DeviceLoading();
}

final class DeviceLoaded extends DeviceState {
  final List<Device> devices;
  final Map<String, DeviceStatus> statusMap;
  final Map<String, DeviceMetrics> metricsMap;
  final String query;
  final int page;
  final int totalPages;
  final bool hasMore;
  final bool isLoadingMore;
  final String? loadMoreError;

  const DeviceLoaded({
    required this.devices,
    required this.statusMap,
    required this.metricsMap,
    required this.query,
    required this.page,
    required this.totalPages,
    required this.hasMore,
    required this.isLoadingMore,
    required this.loadMoreError,
  });

  DeviceLoaded copyWith({
    List<Device>? devices,
    Map<String, DeviceStatus>? statusMap,
    Map<String, DeviceMetrics>? metricsMap,
    String? query,
    int? page,
    int? totalPages,
    bool? hasMore,
    bool? isLoadingMore,
    Object? loadMoreError = _noChange,
  }) {
    return DeviceLoaded(
      devices: devices ?? this.devices,
      statusMap: statusMap ?? this.statusMap,
      metricsMap: metricsMap ?? this.metricsMap,
      query: query ?? this.query,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: identical(loadMoreError, _noChange)
          ? this.loadMoreError
          : loadMoreError as String?,
    );
  }
}

const Object _noChange = Object();

final class DeviceError extends DeviceState {
  final String message;
  const DeviceError({required this.message});
}

// ── Link-flow intermediate states ─────────────────────────────────────────────

/// Emitted while the PATCH /devices/{id}/flow request is in flight.
final class DeviceLinkFlowInProgress extends DeviceState {
  final String deviceId;
  const DeviceLinkFlowInProgress({required this.deviceId});
}

/// Emitted when the device has been successfully linked to a flow.
final class DeviceLinkFlowSuccess extends DeviceState {
  final String flowName;
  const DeviceLinkFlowSuccess({required this.flowName});
}

/// Emitted when linking a flow to a device fails.
final class DeviceLinkFlowFailure extends DeviceState {
  final String message;
  const DeviceLinkFlowFailure({required this.message});
}

// ── Unlink-flow intermediate states ───────────────────────────────────────────

/// Emitted while the DELETE /devices/{id}/flow request is in flight.
final class DeviceUnlinkFlowInProgress extends DeviceState {
  final String deviceId;
  const DeviceUnlinkFlowInProgress({required this.deviceId});
}

/// Emitted when the device has been successfully unlinked from its flow.
final class DeviceUnlinkFlowSuccess extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceUnlinkFlowSuccess({
    required this.deviceId,
    required this.message,
  });
}

/// Emitted when unlinking a flow from a device fails.
final class DeviceUnlinkFlowFailure extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceUnlinkFlowFailure({
    required this.deviceId,
    required this.message,
  });
}

// ── Delete-device intermediate states ─────────────────────────────────────────

final class DeviceDeleteInProgress extends DeviceState {
  final String deviceId;
  const DeviceDeleteInProgress({required this.deviceId});
}

final class DeviceDeleteSuccess extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceDeleteSuccess({required this.deviceId, required this.message});
}

final class DeviceDeleteFailure extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceDeleteFailure({required this.deviceId, required this.message});
}

// ── Reset-WiFi intermediate states ────────────────────────────────────────────

final class DeviceResetWifiInProgress extends DeviceState {
  final String deviceId;
  const DeviceResetWifiInProgress({required this.deviceId});
}

final class DeviceResetWifiSuccess extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceResetWifiSuccess({required this.deviceId, required this.message});
}

final class DeviceResetWifiFailure extends DeviceState {
  final String deviceId;
  final String message;

  const DeviceResetWifiFailure({required this.deviceId, required this.message});
}
