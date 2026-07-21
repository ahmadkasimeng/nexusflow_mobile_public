import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/repositories/device_repository.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:nexusflow_mobile/features/notifications/domain/repositories/notification_history_repository.dart';

part 'home_overview_state.dart';

class HomeOverviewCubit extends Cubit<HomeOverviewState> {
  HomeOverviewCubit({
    required FlowsRepository flowsRepository,
    required DeviceRepository deviceRepository,
    required NotificationHistoryRepository notificationHistoryRepository,
    DateTime Function()? now,
  }) : _flowsRepository = flowsRepository,
       _deviceRepository = deviceRepository,
       _notificationHistoryRepository = notificationHistoryRepository,
       _now = now ?? DateTime.now,
       super(const HomeOverviewState.initial());

  static const int _flowPreviewLimit = 5;
  static const int _devicePreviewLimit = 12;
  static const int _notificationPreviewLimit = 8;
  static const Duration _notificationWindow = Duration(hours: 24);

  final FlowsRepository _flowsRepository;
  final DeviceRepository _deviceRepository;
  final NotificationHistoryRepository _notificationHistoryRepository;
  final DateTime Function() _now;

  Future<void> load({bool refresh = false}) async {
    final loadingStatus = state.hasData || refresh
        ? HomeOverviewStatus.refreshing
        : HomeOverviewStatus.loading;

    emit(
      state.copyWith(
        status: loadingStatus,
        errorMessage: null,
        actionErrorMessage: null,
      ),
    );

    final errors = <String>[];
    var flows = state.flows;
    var totalFlows = state.totalFlows;
    var devices = state.devices;
    var totalDevices = state.totalDevices;
    var deviceStatuses = state.deviceStatuses;
    var notifications = state.notifications;

    final flowsResult = await _flowsRepository.getFlowsPage(
      const PaginationQuery(page: 1, limit: _flowPreviewLimit),
    );
    flowsResult.fold((failure) => errors.add('Flows: ${failure.message}'), (
      page,
    ) {
      flows = page.data;
      totalFlows = page.total;
    });

    final devicesResult = await _deviceRepository.getDevicesPage(
      const PaginationQuery(page: 1, limit: _devicePreviewLimit),
    );
    await devicesResult.fold(
      (failure) async => errors.add('Devices: ${failure.message}'),
      (page) async {
        devices = page.data;
        totalDevices = page.total;
        deviceStatuses = await _fetchDeviceStatuses(page.data);
      },
    );

    final notificationResult = await _notificationHistoryRepository.getHistory(
      since: _now().toUtc().subtract(_notificationWindow),
      limit: _notificationPreviewLimit,
      page: 1,
    );
    notificationResult.fold(
      (failure) => errors.add('Alerts: ${failure.message}'),
      (page) => notifications = page.items,
    );

    final hasLoadedAnything =
        flowsResult.isRight() ||
        devicesResult.isRight() ||
        notificationResult.isRight();

    if (!hasLoadedAnything && !state.hasData) {
      emit(
        state.copyWith(
          status: HomeOverviewStatus.failure,
          errorMessage: errors.join('\n'),
        ),
      );
      return;
    }

    emit(
      HomeOverviewState(
        status: HomeOverviewStatus.loaded,
        flows: flows,
        totalFlows: totalFlows,
        devices: devices,
        totalDevices: totalDevices,
        deviceStatuses: deviceStatuses,
        notifications: notifications,
        pendingHandledNotificationIds: state.pendingHandledNotificationIds,
        lastUpdatedAt: _now().toUtc(),
        errorMessage: errors.isEmpty ? null : errors.join('\n'),
        actionErrorMessage: state.actionErrorMessage,
        actionErrorVersion: state.actionErrorVersion,
      ),
    );
  }

  Future<void> refresh() => load(refresh: true);

  Future<void> markNotificationHandled(
    NotificationHistoryEntry notification,
  ) async {
    if (state.isPendingHandled(notification)) return;

    final pending = {...state.pendingHandledNotificationIds, notification.id};
    emit(
      state.copyWith(
        pendingHandledNotificationIds: pending,
        actionErrorMessage: null,
      ),
    );

    final result = await _notificationHistoryRepository.markHandled(
      notification.id,
    );

    final latest = state;
    final settledPending = {...latest.pendingHandledNotificationIds}
      ..remove(notification.id);

    result.fold(
      (failure) {
        emit(
          latest.copyWith(
            pendingHandledNotificationIds: settledPending,
            actionErrorMessage: failure.message,
            actionErrorVersion: latest.actionErrorVersion + 1,
          ),
        );
      },
      (_) {
        final handledAt = _now().toUtc();
        final incidentId = notification.incidentId?.trim();
        final settledNotifications = latest.notifications
            .map((entry) {
              final sameIncident =
                  incidentId != null &&
                  incidentId.isNotEmpty &&
                  entry.incidentId == incidentId;
              if (entry.id == notification.id || sameIncident) {
                return entry.copyWith(handledAt: handledAt);
              }
              return entry;
            })
            .toList(growable: false);

        emit(
          latest.copyWith(
            notifications: settledNotifications,
            pendingHandledNotificationIds: settledPending,
            actionErrorMessage: null,
          ),
        );
      },
    );
  }

  Future<Map<String, DeviceStatus>> _fetchDeviceStatuses(
    List<Device> devices,
  ) async {
    final entries = await Future.wait(
      devices.map((device) async {
        final result = await _deviceRepository.getDeviceStatus(device.id);
        return result.fold<MapEntry<String, DeviceStatus>?>(
          (_) => null,
          (status) => MapEntry(device.id, status),
        );
      }),
    );

    return Map<String, DeviceStatus>.fromEntries(
      entries.whereType<MapEntry<String, DeviceStatus>>(),
    );
  }
}
