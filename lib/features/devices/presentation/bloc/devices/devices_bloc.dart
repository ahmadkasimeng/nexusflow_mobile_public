import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_utils.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_status_entity.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/delete_device.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/get_device_status.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/get_devices.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/link_flow_to_device.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/listen_device_online.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/reset_device_wifi.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/subscribe_device_metrics.dart';
import 'package:nexusflow_mobile/features/devices/domain/usecases/unlink_flow_from_device.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_events.dart';
import 'package:nexusflow_mobile/features/devices/presentation/bloc/devices/devices_state.dart';

class DeviceBloc extends Bloc<DeviceEvent, DeviceState> {
  final GetDevices getDevices;
  final GetDeviceStatus getDeviceStatus;
  final SubscribeToDeviceStatus subscribeToDeviceStatus;
  final MqttConnectionBloc mqttConnectionBloc;
  final SubscribeToDeviceMetrics subscribeToDeviceMetrics;
  final LinkFlowToDevice linkFlowToDevice;
  final UnlinkFlowFromDevice unlinkFlowFromDevice;
  final DeleteDevice deleteDevice;
  final ResetDeviceWifi resetDeviceWifi;

  // Track active subscriptions by topic and only subscribe once per topic
  // during the bloc lifecycle.
  final Map<String, StreamSubscription> _statusSubscriptions = {};
  final Map<String, StreamSubscription> _metricsSubscriptions = {};
  StreamSubscription<MqttConnectionState>? _mqttConnectionSub;
  Timer? _searchDebounce;
  DeviceLoaded? _latestLoadedState;

  DeviceBloc({
    required this.getDevices,
    required this.getDeviceStatus,
    required this.subscribeToDeviceStatus,
    required this.mqttConnectionBloc,
    required this.subscribeToDeviceMetrics,
    required this.linkFlowToDevice,
    required this.unlinkFlowFromDevice,
    required this.deleteDevice,
    required this.resetDeviceWifi,
  }) : super(const DeviceInitial()) {
    on<LoadDevicesEvent>(_onLoadDevices);
    on<RefreshDevicesEvent>(_onRefreshDevices);
    on<LoadMoreDevicesEvent>(_onLoadMoreDevices);
    on<SearchDevicesEvent>(_onSearchDevices);
    on<UpdateDeviceStatusEvent>(_onUpdateDeviceStatus);
    on<UpdateDeviceMetricsEvent>(_onUpdateDeviceMetrics);
    on<MqttStateChangedEvent>(_onMqttStateChanged);
    on<LinkFlowToDeviceEvent>(_onLinkFlowToDevice);
    on<UnlinkFlowFromDeviceEvent>(_onUnlinkFlowFromDevice);
    on<DeleteDeviceEvent>(_onDeleteDevice);
    on<ResetDeviceWifiEvent>(_onResetDeviceWifi);

    // Listen to MQTT connection state changes.
    _mqttConnectionSub = mqttConnectionBloc.stream.listen((mqttState) {
      if (!isClosed) {
        add(MqttStateChangedEvent(mqttState));
      }
    });
  }

  Future<void> _onLoadDevices(
    LoadDevicesEvent event,
    Emitter<DeviceState> emit,
  ) async {
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;
    emit(const DeviceLoading());

    await _loadFirstPage(
      emit,
      query: _normalizeQuery(event.query),
      previousLoaded: previousLoaded,
    );
  }

  Future<void> _onRefreshDevices(
    RefreshDevicesEvent event,
    Emitter<DeviceState> emit,
  ) async {
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;
    final query = previousLoaded?.query ?? '';

    emit(const DeviceLoading());
    AppLogger.i(
      'Refreshing the first device page '
      '(statusSubs=${_statusSubscriptions.length}, metricsSubs=${_metricsSubscriptions.length})',
    );

    await _loadFirstPage(emit, query: query, previousLoaded: previousLoaded);
  }

  Future<void> _loadFirstPage(
    Emitter<DeviceState> emit, {
    required String query,
    DeviceLoaded? previousLoaded,
  }) async {
    final devicesResult = await _fetchDevicesPage(page: 1, query: query);
    if (devicesResult.isLeft()) {
      devicesResult.fold(
        (failure) => emit(DeviceError(message: failure.message)),
        (_) {},
      );
      return;
    }

    final pageResult = devicesResult.getOrElse(
      () => throw StateError('Expected paginated devices result'),
    );

    final devices = pageResult.data;
    final statusMap = await _fetchInitialStatuses(devices);
    final metricsMap = _buildMetricsMap(
      devices: devices,
      previousMetricsMap:
          previousLoaded?.metricsMap ?? const <String, DeviceMetrics>{},
    );

    _emitLoaded(
      emit,
      DeviceLoaded(
        devices: devices,
        statusMap: statusMap,
        metricsMap: metricsMap,
        query: query,
        page: pageResult.page,
        totalPages: pageResult.totalPages,
        hasMore: pageResult.hasMore,
        isLoadingMore: false,
        loadMoreError: null,
      ),
    );

    if (mqttConnectionBloc.state is MqttConnected) {
      _startRealtimeSubscriptions(devices);
      return;
    }

    AppLogger.w(
      'MQTT not connected yet; loaded devices with REST statuses only.',
    );
  }

  Future<void> _onLoadMoreDevices(
    LoadMoreDevicesEvent event,
    Emitter<DeviceState> emit,
  ) async {
    if (state is! DeviceLoaded) return;
    final current = state as DeviceLoaded;

    if (!current.hasMore || current.isLoadingMore) {
      return;
    }

    emit(current.copyWith(isLoadingMore: true, loadMoreError: null));

    final nextPageResult = await _fetchDevicesPage(
      page: current.page + 1,
      query: current.query,
    );

    if (nextPageResult.isLeft()) {
      nextPageResult.fold(
        (failure) => emit(
          current.copyWith(
            isLoadingMore: false,
            loadMoreError: failure.message,
          ),
        ),
        (_) {},
      );
      return;
    }

    final pageResult = nextPageResult.getOrElse(
      () => throw StateError('Expected paginated devices result'),
    );

    final existingIds = current.devices.map((d) => d.id).toSet();
    final newlyAddedDevices = pageResult.data
        .where((device) => !existingIds.contains(device.id))
        .toList(growable: false);

    final mergedDevices = appendUniqueById<Device>(
      existing: current.devices,
      incoming: pageResult.data,
      idOf: (device) => device.id,
    );

    final newStatuses = await _fetchInitialStatuses(newlyAddedDevices);
    final mergedStatusMap = Map<String, DeviceStatus>.from(current.statusMap)
      ..addAll(newStatuses);

    final mergedMetricsMap = _buildMetricsMap(
      devices: mergedDevices,
      previousMetricsMap: current.metricsMap,
    );

    _emitLoaded(
      emit,
      current.copyWith(
        devices: mergedDevices,
        statusMap: mergedStatusMap,
        metricsMap: mergedMetricsMap,
        page: pageResult.page,
        totalPages: pageResult.totalPages,
        hasMore: pageResult.hasMore,
        isLoadingMore: false,
        loadMoreError: null,
      ),
    );

    if (mqttConnectionBloc.state is MqttConnected &&
        newlyAddedDevices.isNotEmpty) {
      _startRealtimeSubscriptions(newlyAddedDevices);
    }
  }

  Future<void> _onSearchDevices(
    SearchDevicesEvent event,
    Emitter<DeviceState> emit,
  ) async {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!isClosed) {
        add(LoadDevicesEvent(query: event.query));
      }
    });
  }

  Future<Map<String, DeviceStatus>> _fetchInitialStatuses(
    List<Device> devices,
  ) async {
    final statusMap = <String, DeviceStatus>{};

    await Future.wait(
      devices.map((device) async {
        final statusResult = await getDeviceStatus(
          DeviceStatusParams(deviceId: device.id),
        );

        statusResult.fold(
          (failure) {
            AppLogger.w('Initial device status fetch failed');
            statusMap[device.id] = DeviceStatus(
              deviceId: device.id,
              isOnline:
                  (device.status?.toLowerCase() == 'online') || device.isOnline,
              lastSeen: device.lastSeen ?? device.lastActiveAt,
            );
          },
          (status) {
            statusMap[device.id] = status;
          },
        );
      }),
    );

    return statusMap;
  }

  void _startRealtimeSubscriptions(List<Device> devices) {
    final liveMacAddresses = devices.map((device) => device.macAddress).toSet();
    _removeStaleRealtimeSubscriptions(liveMacAddresses);

    for (final device in devices) {
      final statusTopic = device.deviceOnlineStatusTopic;
      if (statusTopic == null || statusTopic.trim().isEmpty) {
        AppLogger.w('Skipping a realtime status subscription: missing topic');
      } else if (!_statusSubscriptions.containsKey(statusTopic)) {
        _subscribeToDeviceStatus(device.id, statusTopic);
      }

      final metricsTopic = device.deviceMetricsTopic;
      if (metricsTopic == null || metricsTopic.trim().isEmpty) {
        AppLogger.w('Skipping a realtime metrics subscription: missing topic');
      } else if (!_metricsSubscriptions.containsKey(metricsTopic)) {
        _subscribeToMetrics(
          macAddress: device.macAddress,
          metricsTopic: metricsTopic,
        );
      }
    }
  }

  void _removeStaleRealtimeSubscriptions(Set<String> _) {
    // Intentionally disabled: do not cancel/unsubscribe stale topics.
    // Keeping existing subscriptions avoids unsubscribe/resubscribe churn.
  }

  void _subscribeToDeviceStatus(String deviceId, String statusTopic) {
    if (_statusSubscriptions.containsKey(statusTopic)) {
      return;
    }

    late final StreamSubscription sub;
    sub =
        subscribeToDeviceStatus(
          SubscribeParams(deviceId: deviceId, statusTopic: statusTopic),
        ).listen((result) {
          // Ignore events from stale subscriptions that were replaced but not yet
          // fully cancelled.
          if (!identical(_statusSubscriptions[statusTopic], sub)) return;

          result.fold(
            (failure) => AppLogger.e('Realtime device status stream failed'),
            (status) {
              if (!isClosed) {
                add(
                  UpdateDeviceStatusEvent(
                    deviceId: deviceId,
                    isOnline: status.isOnline,
                    lastSeen: status.lastSeen,
                  ),
                );
              }
            },
          );
        });

    _statusSubscriptions[statusTopic] = sub;
  }

  void _subscribeToMetrics({
    required String macAddress,
    required String metricsTopic,
  }) {
    if (_metricsSubscriptions.containsKey(metricsTopic)) {
      return;
    }

    late final StreamSubscription sub;
    sub =
        subscribeToDeviceMetrics(
          MetricsParams(macAddress: macAddress, metricsTopic: metricsTopic),
        ).listen((result) {
          // Ignore events from stale subscriptions that were replaced but not yet
          // fully cancelled.
          if (!identical(_metricsSubscriptions[metricsTopic], sub)) return;

          result.fold(
            (failure) => AppLogger.e('Realtime device metrics stream failed'),
            (metrics) {
              if (!isClosed) {
                add(
                  UpdateDeviceMetricsEvent(
                    macAddress: macAddress,
                    metrics: metrics,
                  ),
                );
              }
            },
          );
        });

    _metricsSubscriptions[metricsTopic] = sub;
  }

  void _onUpdateDeviceStatus(
    UpdateDeviceStatusEvent event,
    Emitter<DeviceState> emit,
  ) {
    if (state is! DeviceLoaded) return;
    final current = state as DeviceLoaded;

    final updatedMap = Map<String, DeviceStatus>.from(current.statusMap);

    updatedMap[event.deviceId] = DeviceStatus(
      deviceId: event.deviceId,
      isOnline: event.isOnline,
      lastSeen: event.lastSeen,
    );

    _emitLoaded(emit, current.copyWith(statusMap: updatedMap));
  }

  void _onUpdateDeviceMetrics(
    UpdateDeviceMetricsEvent event,
    Emitter<DeviceState> emit,
  ) {
    if (state is! DeviceLoaded) return;
    final current = state as DeviceLoaded;
    final updatedMap = Map<String, DeviceMetrics>.from(current.metricsMap);
    updatedMap[event.macAddress] = event.metrics;
    _emitLoaded(emit, current.copyWith(metricsMap: updatedMap));
  }

  /// When the global MQTT connection changes, auto-reload devices if
  /// the connection just became available.
  void _onMqttStateChanged(
    MqttStateChangedEvent event,
    Emitter<DeviceState> emit,
  ) {
    if (event.mqttState is MqttConnected) {
      if (state is DeviceInitial || state is DeviceError) {
        add(LoadDevicesEvent(query: _latestLoadedState?.query ?? ''));
        return;
      }

      if (state is DeviceLoaded) {
        final loaded = state as DeviceLoaded;
        _startRealtimeSubscriptions(loaded.devices);
      }
      return;
    }

    if (event.mqttState is MqttConnectionError && state is! DeviceLoaded) {
      final error = event.mqttState as MqttConnectionError;
      emit(DeviceError(message: 'MQTT: ${error.message}'));
    }
  }

  Future<void> _onLinkFlowToDevice(
    LinkFlowToDeviceEvent event,
    Emitter<DeviceState> emit,
  ) async {
    // Stash the last DeviceLoaded so we can restore it after the transient states.
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;

    emit(DeviceLinkFlowInProgress(deviceId: event.deviceId));

    final result = await linkFlowToDevice(
      LinkFlowParams(deviceId: event.deviceId, flowId: event.flowId),
    );

    result.fold(
      (failure) {
        AppLogger.e('Linking flow to device failed');
        emit(DeviceLinkFlowFailure(message: failure.message));
        // Restore the device list so the page doesn't go blank.
        if (previousLoaded != null) _emitLoaded(emit, previousLoaded);
      },
      (linkedDevice) {
        AppLogger.i('Flow linked to device successfully');

        emit(DeviceLinkFlowSuccess(flowName: event.flowName));

        if (previousLoaded == null) {
          add(LoadDevicesEvent(query: ''));
          return;
        }

        final linkedFlowId = linkedDevice.activeFlowId ?? event.flowId;
        final updatedDevices = previousLoaded.devices
            .map((device) {
              if (device.id == event.deviceId) {
                return device.copyWith(activeFlowId: linkedFlowId);
              }

              // Keep local state consistent when a flow can only be linked
              // to one device at a time.
              if (device.activeFlowId == linkedFlowId) {
                return device.copyWith(activeFlowId: null);
              }

              return device;
            })
            .toList(growable: false);

        _emitLoaded(emit, previousLoaded.copyWith(devices: updatedDevices));
      },
    );
  }

  Future<void> _onUnlinkFlowFromDevice(
    UnlinkFlowFromDeviceEvent event,
    Emitter<DeviceState> emit,
  ) async {
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;

    emit(DeviceUnlinkFlowInProgress(deviceId: event.deviceId));

    final result = await unlinkFlowFromDevice(
      UnlinkFlowParams(deviceId: event.deviceId),
    );

    result.fold(
      (failure) {
        AppLogger.e('Unlinking flow from device failed');
        emit(
          DeviceUnlinkFlowFailure(
            deviceId: event.deviceId,
            message: failure.message,
          ),
        );
        if (previousLoaded != null) _emitLoaded(emit, previousLoaded);
      },
      (message) {
        AppLogger.i('Flow unlinked from device successfully');

        emit(
          DeviceUnlinkFlowSuccess(deviceId: event.deviceId, message: message),
        );

        if (previousLoaded == null) {
          add(const LoadDevicesEvent());
          return;
        }

        final updatedDevices = previousLoaded.devices
            .map((device) {
              if (device.id == event.deviceId) {
                return device.copyWith(activeFlowId: null);
              }
              return device;
            })
            .toList(growable: false);

        _emitLoaded(emit, previousLoaded.copyWith(devices: updatedDevices));
      },
    );
  }

  Future<void> _onDeleteDevice(
    DeleteDeviceEvent event,
    Emitter<DeviceState> emit,
  ) async {
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;

    emit(DeviceDeleteInProgress(deviceId: event.deviceId));

    final result = await deleteDevice(
      DeleteDeviceParams(deviceId: event.deviceId),
    );
    if (result.isLeft()) {
      result.fold((failure) {
        AppLogger.e('Deleting device failed');
        emit(
          DeviceDeleteFailure(
            deviceId: event.deviceId,
            message: failure.message,
          ),
        );
        if (previousLoaded != null) {
          _emitLoaded(emit, previousLoaded);
        }
      }, (_) {});
      return;
    }

    final message = result.getOrElse(() => 'Device deleted successfully');
    emit(DeviceDeleteSuccess(deviceId: event.deviceId, message: message));

    if (previousLoaded == null) {
      add(const LoadDevicesEvent());
      return;
    }

    Device? deletedDevice;
    for (final device in previousLoaded.devices) {
      if (device.id == event.deviceId) {
        deletedDevice = device;
        break;
      }
    }

    final updatedDevices = previousLoaded.devices
        .where((device) => device.id != event.deviceId)
        .toList(growable: false);

    final updatedStatusMap = Map<String, DeviceStatus>.from(
      previousLoaded.statusMap,
    )..remove(event.deviceId);

    final updatedMetricsMap = Map<String, DeviceMetrics>.from(
      previousLoaded.metricsMap,
    );
    if (deletedDevice != null) {
      updatedMetricsMap.remove(deletedDevice.macAddress);
    }

    _emitLoaded(
      emit,
      previousLoaded.copyWith(
        devices: updatedDevices,
        statusMap: updatedStatusMap,
        metricsMap: updatedMetricsMap,
      ),
    );
  }

  Future<void> _onResetDeviceWifi(
    ResetDeviceWifiEvent event,
    Emitter<DeviceState> emit,
  ) async {
    final previousLoaded = state is DeviceLoaded
        ? state as DeviceLoaded
        : _latestLoadedState;

    final topic = event.resetWifiTopic.trim();
    if (topic.isEmpty) {
      emit(
        DeviceResetWifiFailure(
          deviceId: event.deviceId,
          message: 'Reset Wi-Fi topic is unavailable for this device.',
        ),
      );
      if (previousLoaded != null) {
        _emitLoaded(emit, previousLoaded);
      }
      return;
    }

    emit(DeviceResetWifiInProgress(deviceId: event.deviceId));

    final result = await resetDeviceWifi(
      ResetDeviceWifiParams(resetWifiTopic: topic),
    );

    result.fold(
      (failure) {
        AppLogger.e('Resetting device Wi-Fi failed');
        emit(
          DeviceResetWifiFailure(
            deviceId: event.deviceId,
            message: failure.message,
          ),
        );
        if (previousLoaded != null) {
          _emitLoaded(emit, previousLoaded);
        }
      },
      (_) {
        emit(
          DeviceResetWifiSuccess(
            deviceId: event.deviceId,
            message: 'Reset Wi-Fi command sent.',
          ),
        );
        if (previousLoaded != null) {
          _emitLoaded(emit, previousLoaded);
        }
      },
    );
  }

  Map<String, DeviceMetrics> _buildMetricsMap({
    required List<Device> devices,
    required Map<String, DeviceMetrics> previousMetricsMap,
  }) {
    final metricsMap = <String, DeviceMetrics>{};
    for (final device in devices) {
      final metrics = previousMetricsMap[device.macAddress];
      if (metrics != null) {
        metricsMap[device.macAddress] = metrics;
      }
    }
    return metricsMap;
  }

  Future<Either<Failure, PaginatedResult<Device>>> _fetchDevicesPage({
    required int page,
    required String query,
  }) {
    return getDevices(
      GetDevicesParams(
        page: page,
        limit: kDefaultPageSize,
        search: query.isEmpty ? null : query,
      ),
    );
  }

  void _emitLoaded(Emitter<DeviceState> emit, DeviceLoaded loaded) {
    _latestLoadedState = loaded;
    emit(loaded);
  }

  String _normalizeQuery(String query) => query.trim();

  @override
  Future<void> close() async {
    _searchDebounce?.cancel();
    await _mqttConnectionSub?.cancel();
    for (final sub in _statusSubscriptions.values) {
      await sub.cancel();
    }
    _statusSubscriptions.clear();
    for (final sub in _metricsSubscriptions.values) {
      await sub.cancel();
    }
    _metricsSubscriptions.clear();
    return super.close();
  }
}
