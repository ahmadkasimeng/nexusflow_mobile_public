part of 'iot_modules_bloc.dart';

sealed class IoTModulesState {}

final class IoTModuleInitial extends IoTModulesState {}

final class IoTModuleLoading extends IoTModulesState {}

final class IoTModulesLoaded extends IoTModulesState {
  final List<IoTModule> modules;
  final Map<String, List<ChartDataPoint>> chartHistory;
  final String? actionErrorMessage;
  final int actionErrorVersion;

  IoTModulesLoaded(
    this.modules, {
    this.chartHistory = const {},
    this.actionErrorMessage,
    this.actionErrorVersion = 0,
  });

  IoTModulesLoaded copyWith({
    List<IoTModule>? modules,
    Map<String, List<ChartDataPoint>>? chartHistory,
    Object? actionErrorMessage = _noChange,
    int? actionErrorVersion,
  }) {
    return IoTModulesLoaded(
      modules ?? this.modules,
      chartHistory: chartHistory ?? this.chartHistory,
      actionErrorMessage: identical(actionErrorMessage, _noChange)
          ? this.actionErrorMessage
          : actionErrorMessage as String?,
      actionErrorVersion: actionErrorVersion ?? this.actionErrorVersion,
    );
  }
}

const Object _noChange = Object();

final class IoTModulesError extends IoTModulesState {
  final String message;
  final bool canRetryMqtt;

  IoTModulesError(this.message, {this.canRetryMqtt = false});
}
