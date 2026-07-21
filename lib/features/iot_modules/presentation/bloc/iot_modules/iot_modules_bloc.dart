import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/mqtt_command.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/repositories/iot_modules_repository.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/subscribe_module_data.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/publish_module_command.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/usecases/set_module_skip_logic.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/chart_view.dart';

part 'iot_modules_event.dart';
part 'iot_modules_state.dart';

/// Manages IoT module data (sensors/actuators) for a specific flow.
///
/// **Connection lifecycle** is delegated to [MqttConnectionBloc].
/// This BLoC uses Use Cases to subscribe to topics and publish commands.
class IoTModulesBloc extends Bloc<IotModulesEvent, IoTModulesState> {
  static const int _maxChartDataPoints = 80;

  final IoTModulesRepository _repository;
  final MqttConnectionBloc _mqttConnectionBloc;
  final MqttConnectionManager _mqttConnectionManager;
  final SubscribeModuleData _subscribeModuleData;
  final PublishModuleCommand _publishModuleCommand;
  final SetModuleSkipLogic _setModuleSkipLogic;

  final Map<String, StreamSubscription> _subscriptions = {};
  StreamSubscription<MqttConnectionState>? _mqttConnectionSub;
  String? _activeFlowId;

  IoTModulesBloc({
    required IoTModulesRepository repository,
    required MqttConnectionBloc mqttConnectionBloc,
    required MqttConnectionManager mqttConnectionManager,
    required SubscribeModuleData subscribeModuleData,
    required PublishModuleCommand publishModuleCommand,
    required SetModuleSkipLogic setModuleSkipLogic,
  }) : _repository = repository,
       _mqttConnectionBloc = mqttConnectionBloc,
       _mqttConnectionManager = mqttConnectionManager,
       _subscribeModuleData = subscribeModuleData,
       _publishModuleCommand = publishModuleCommand,
       _setModuleSkipLogic = setModuleSkipLogic,
       super(IoTModuleInitial()) {
    on<LoadIoTModules>(_onLoadDashboard);
    on<MqttMessageReceived>(_onMqttMessageReceived);
    on<UpdateActuator>(_onUpdateActuator);
    on<SetModuleFloating>(_onSetModuleFloating);
    on<ClearChartSeries>(_onClearChartSeries);

    _mqttConnectionSub = _mqttConnectionBloc.stream.listen((mqttState) {
      if (isClosed) return;

      if (mqttState is MqttConnected && state is IoTModulesLoaded) {
        final loaded = state as IoTModulesLoaded;
        _syncSubscriptionsForModules(loaded.modules);
      }

      if (mqttState is MqttDisconnected ||
          mqttState is MqttConnectionError ||
          mqttState is MqttPaused) {
        unawaited(_clearSubscriptions());
      }
    });
  }

  Future<void> _onLoadDashboard(
    LoadIoTModules event,
    Emitter<IoTModulesState> emit,
  ) async {
    emit(IoTModuleLoading());
    _activeFlowId = event.flowId;

    // Module configuration comes from REST and must remain available even when
    // realtime MQTT updates are temporarily unavailable. Let the connection
    // manager continue establishing/retrying the session in the background.
    unawaited(_ensureMqttConnection(retryNow: event.retryMqttNow));

    final result = await _repository.getModules(event.flowId);

    await result.fold(
      (failure) async {
        emit(IoTModulesError(failure.message));
      },
      (modules) async {
        // Clear subscriptions for the previous module set before exposing the
        // new REST result. The loaded modules then act as the desired topic set
        // until MQTT connects (or reconnects).
        await _clearSubscriptions();
        emit(IoTModulesLoaded(modules));

        // The connection may have completed before REST, in which case the
        // connection-state stream event was observed while this BLoC was still
        // loading. Check the transport directly so that race is not missed.
        if (_mqttConnectionManager.isConnected) {
          await _syncSubscriptionsForModules(modules);
        }
      },
    );
  }

  Future<void> _ensureMqttConnection({required bool retryNow}) async {
    try {
      if (retryNow) {
        await _mqttConnectionManager.retryNow(resetBackoff: true);
      } else {
        await _mqttConnectionManager.ensureConnected();
      }
    } catch (_, stackTrace) {
      AppLogger.e(
        'MQTT: Background connection attempt failed',
        stackTrace: stackTrace,
      );
    }
  }

  void _subscribeToTopic(String topic) {
    if (_subscriptions.containsKey(topic)) return;

    late final StreamSubscription sub;
    sub = _subscribeModuleData(SubscribeModuleParams(topic: topic)).listen(
      (result) {
        result.fold(
          (failure) => AppLogger.e('MQTT topic stream reported an error'),
          (data) {
            if (!isClosed) {
              add(MqttMessageReceived(topic: topic, data: data));
            }
          },
        );
      },
      onDone: () {
        if (identical(_subscriptions[topic], sub)) {
          _subscriptions.remove(topic);
          AppLogger.w('MQTT topic stream closed');
        }
      },
      onError: (Object _, StackTrace s) {
        AppLogger.e('MQTT topic stream error', stackTrace: s);
      },
    );

    _subscriptions[topic] = sub;
  }

  void _onMqttMessageReceived(
    MqttMessageReceived event,
    Emitter<IoTModulesState> emit,
  ) {
    if (state is! IoTModulesLoaded) return;
    final currentState = state as IoTModulesLoaded;

    try {
      final data = Map<String, dynamic>.of(event.data)
        ..putIfAbsent('__receivedAt', () => DateTime.now().toIso8601String());

      final updatedChartHistory = _appendChartPointsForTopic(
        currentState,
        event.topic,
        data,
      );

      // Match against both sensor topic AND actuator responseTopic.
      final updatedModules = currentState.modules.map((module) {
        if (module.topic == event.topic ||
            module.responseTopic == event.topic) {
          return module.copyWith(outputResponse: data);
        }
        return module;
      }).toList();

      emit(
        currentState.copyWith(
          modules: updatedModules,
          chartHistory: updatedChartHistory,
        ),
      );
    } catch (_) {
      AppLogger.e('MQTT message processing failed');
    }
  }

  void _onClearChartSeries(
    ClearChartSeries event,
    Emitter<IoTModulesState> emit,
  ) {
    if (state is! IoTModulesLoaded) return;
    final currentState = state as IoTModulesLoaded;
    final chartHistory = Map<String, List<ChartDataPoint>>.of(
      currentState.chartHistory,
    );

    for (final key in event.chartKeys) {
      chartHistory.remove(key);
    }

    emit(currentState.copyWith(chartHistory: Map.unmodifiable(chartHistory)));
  }

  Future<void> _onUpdateActuator(
    UpdateActuator event,
    Emitter<IoTModulesState> emit,
  ) async {
    if (state is! IoTModulesLoaded) return;
    final currentState = state as IoTModulesLoaded;

    // Determine command code based on data type.
    final int cmdCode;
    switch (event.module.entityType) {
      case IoTEntityType.pwmOutput:
        cmdCode = MqttCommandCodes.analogWrite;
        break;
      case IoTEntityType.dacOutput:
        cmdCode = MqttCommandCodes.dacWrite;
        break;
      case IoTEntityType.servoMotor:
        cmdCode = MqttCommandCodes.servoPosition;
        break;
      case IoTEntityType.digitalOutput:
      case IoTEntityType.ledOutput:
        cmdCode = MqttCommandCodes.digitalWrite;
        break;
      default:
        return; // Sensors and non-actuators don't receive commands via this handler
    }

    final commandTopic = event.module.commandTopic?.trim();
    if (commandTopic == null || commandTopic.isEmpty) {
      emit(
        currentState.copyWith(
          actionErrorMessage:
              'Link a device to this flow before sending output commands.',
          actionErrorVersion: currentState.actionErrorVersion + 1,
        ),
      );
      return;
    }

    // Use module's responseTopic so ESP32 replies to the right topic.
    final responseTopic = event.module.responseTopic ?? 'esp/response';

    final command = MqttCommand(
      cmd: cmdCode,
      pin: event.module.pin!,
      value: event.value,
      topic: responseTopic,
    );

    // Publish to the module's command topic (usually "esp/cmd").
    final result = await _publishModuleCommand(
      PublishCommandParams(topic: commandTopic, payload: command.toJson()),
    );

    result.fold(
      (failure) => AppLogger.e('MQTT command publish failed'),
      (_) => AppLogger.d('✅ Published command to actuator'),
    );
  }

  Future<void> _onSetModuleFloating(
    SetModuleFloating event,
    Emitter<IoTModulesState> emit,
  ) async {
    if (state is! IoTModulesLoaded) return;

    final flowId = _activeFlowId;
    final nodeId = event.module.nodeId?.trim();
    if (flowId == null || flowId.isEmpty || nodeId == null || nodeId.isEmpty) {
      AppLogger.w('Skip-logic update skipped: missing flowId or nodeId');
      return;
    }

    final previousFloating = event.module.isFloating;
    final currentState = state as IoTModulesLoaded;
    emit(
      currentState.copyWith(
        modules: _replaceModuleByNodeId(
          currentState.modules,
          nodeId,
          (module) => module.copyWith(isFloating: event.isFloating),
        ),
      ),
    );

    final result = await _setModuleSkipLogic(
      SetModuleSkipLogicParams(
        flowId: flowId,
        nodeId: nodeId,
        skip: event.isFloating,
      ),
    );

    result.fold((failure) {
      AppLogger.e('Skip-logic update failed');
      if (state is IoTModulesLoaded) {
        final loaded = state as IoTModulesLoaded;
        emit(
          loaded.copyWith(
            modules: _replaceModuleByNodeId(
              loaded.modules,
              nodeId,
              (module) => module.copyWith(isFloating: previousFloating),
            ),
          ),
        );
      }
    }, (_) => AppLogger.d('✅ Updated GPIO output control mode'));
  }

  List<IoTModule> _replaceModuleByNodeId(
    List<IoTModule> modules,
    String nodeId,
    IoTModule Function(IoTModule module) update,
  ) {
    return modules.map((module) {
      if (module.nodeId == nodeId) return update(module);
      return module;
    }).toList();
  }

  Map<String, List<ChartDataPoint>> _appendChartPointsForTopic(
    IoTModulesLoaded state,
    String topic,
    Map<String, dynamic> data,
  ) {
    final chartHistory = Map<String, List<ChartDataPoint>>.of(
      state.chartHistory,
    );

    for (final module in state.modules) {
      if (module.topic != topic && module.responseTopic != topic) continue;

      for (final definition in iotChartSeriesDefinitionsForModule(module)) {
        final point = definition.dataPointFrom(data);
        if (point == null) continue;

        final key = definition.storageKey(module);
        final points = [...?chartHistory[key], point];
        if (points.length > _maxChartDataPoints) {
          points.removeRange(0, points.length - _maxChartDataPoints);
        }
        chartHistory[key] = List.unmodifiable(points);
      }
    }

    return Map.unmodifiable(chartHistory);
  }

  Future<void> _clearSubscriptions() async {
    final subs = _subscriptions.values.toList();
    _subscriptions.clear();
    await Future.wait(
      subs.map((sub) async {
        try {
          await sub.cancel();
        } catch (_) {}
      }),
    );
  }

  Future<void> _syncSubscriptionsForModules(
    List<IoTModule> modules, {
    bool replaceExisting = false,
  }) async {
    final topics = <String>{};
    for (final module in modules) {
      final dataTopic = module.topic?.trim();
      if (module.moduleType == IoTEntityPeripheral.sensor &&
          dataTopic != null &&
          dataTopic.isNotEmpty) {
        topics.add(dataTopic);
      }
      if (module.moduleType == IoTEntityPeripheral.actuator &&
          module.responseTopic != null) {
        topics.add(module.responseTopic!);
      }
    }

    if (replaceExisting) {
      await _clearSubscriptions();
      for (final topic in topics) {
        _subscribeToTopic(topic);
      }
      return;
    }

    final staleTopics = _subscriptions.keys
        .where((topic) => !topics.contains(topic))
        .toList();
    for (final topic in staleTopics) {
      final sub = _subscriptions.remove(topic);
      if (sub != null) {
        try {
          await sub.cancel();
        } catch (_) {}
      }
    }

    for (final topic in topics) {
      _subscribeToTopic(topic);
    }
  }

  @override
  Future<void> close() async {
    await _mqttConnectionSub?.cancel();
    await _clearSubscriptions();
    return super.close();
  }
}
