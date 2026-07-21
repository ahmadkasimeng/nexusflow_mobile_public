import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/output_control_mode_switch.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/output_level_slider_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_module_chart_panel.dart';

typedef OutputLevelReader = double Function(IoTModule module);
typedef OutputValuePreviewBuilder =
    Widget Function(BuildContext context, double value);

/// Shared behavior for analog-style output cards that need command confirmation.
class OutputLevelActuatorCard extends StatefulWidget {
  final IoTModule module;
  final String title;
  final String subtitle;
  final IconData icon;
  final OutputLevelReader readValue;
  final double min;
  final double max;
  final int? divisions;
  final String minLabel;
  final String maxLabel;
  final OutputValuePreviewBuilder? valuePreviewBuilder;
  final VoidCallback? onLongPress;

  const OutputLevelActuatorCard({
    super.key,
    required this.module,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.readValue,
    this.min = 0,
    this.max = 255,
    this.divisions = 255,
    this.minLabel = 'OFF',
    this.maxLabel = 'MAX',
    this.valuePreviewBuilder,
    this.onLongPress,
  });

  @override
  State<OutputLevelActuatorCard> createState() =>
      _OutputLevelActuatorCardState();
}

class _OutputLevelActuatorCardState extends State<OutputLevelActuatorCard> {
  static const _responseTimeout = Duration(milliseconds: 1500);

  late double _localValue;
  bool _isDragging = false;
  bool _isPending = false;
  bool _timedOutWithoutConfirmation = false;
  double _pendingValue = 0;
  String? _lastResponseMarker;
  Timer? _pendingTimer;

  @override
  void initState() {
    super.initState();
    _localValue = _getModuleValue();
    _lastResponseMarker = _responseMarker();
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant OutputLevelActuatorCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.module.id != widget.module.id) {
      _pendingTimer?.cancel();
      _isDragging = false;
      _isPending = false;
      _timedOutWithoutConfirmation = false;
      _localValue = _getModuleValue();
      _lastResponseMarker = _responseMarker();
      return;
    }

    final responseValue = _getModuleValue();
    final responseMarker = _responseMarker();
    final hasNewResponse =
        responseMarker != null && responseMarker != _lastResponseMarker;

    if (hasNewResponse) {
      _lastResponseMarker = responseMarker;

      if (_isPending && _matchesPending(responseValue)) {
        _pendingTimer?.cancel();
        _isPending = false;
        _timedOutWithoutConfirmation = false;
        if (!_isDragging) _localValue = responseValue;
        return;
      }

      if (!_isPending && !_isDragging) {
        _timedOutWithoutConfirmation = false;
        _localValue = responseValue;
        return;
      }
    }

    if (!_isDragging && !_isPending && !_timedOutWithoutConfirmation) {
      _localValue = responseValue;
    }
  }

  double _getModuleValue() {
    return widget
        .readValue(widget.module)
        .clamp(widget.min, widget.max)
        .toDouble();
  }

  String? _responseMarker() {
    return widget.module.outputResponse['__receivedAt']?.toString();
  }

  bool _matchesPending(double responseValue) {
    return responseValue.round() == _pendingValue.round();
  }

  void _startPendingTimeout() {
    _pendingTimer?.cancel();
    _pendingTimer = Timer(_responseTimeout, () {
      if (!mounted || !_isPending) return;
      setState(() {
        _isPending = false;
        _timedOutWithoutConfirmation = true;
        _localValue = widget.min;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final chartDefinitions = iotChartSeriesDefinitionsForModule(widget.module);
    final chartKey = chartDefinitions.isEmpty
        ? null
        : iotChartVisibilityKeyFor(widget.module, chartDefinitions);
    final chartGroupKey = iotChartVisibilityGroupFor(widget.module);

    return OutputLevelSliderCard(
      title: widget.title,
      subtitle: widget.subtitle,
      icon: widget.icon,
      value: _localValue,
      min: widget.min,
      max: widget.max,
      divisions: widget.divisions,
      minLabel: widget.minLabel,
      maxLabel: widget.maxLabel,
      valuePreview: widget.valuePreviewBuilder?.call(context, _localValue),
      headerAction: chartKey == null
          ? null
          : IotChartVisibilityButton(
              chartKey: chartKey,
              groupKey: chartGroupKey,
            ),
      expandedContent: chartKey == null
          ? null
          : IotChartVisibilityExpansion(
              chartKey: chartKey,
              child: IotModuleChartPanel(
                module: widget.module,
                definitions: chartDefinitions,
              ),
            ),
      onLongPress: widget.onLongPress,
      isReadOnly: !widget.module.isUiControllable,
      controlModeSwitch: widget.module.supportsOutputControlMode
          ? OutputControlModeSwitch(module: widget.module)
          : null,
      onChangeStart: (_) {
        _isDragging = true;
      },
      onChanged: (value) {
        setState(() {
          _localValue = value;
        });
      },
      onChangeEnd: (value) {
        final commandValue = value.round();
        if (!widget.module.hasCommandTopic) {
          setState(() {
            _isDragging = false;
            _isPending = false;
            _timedOutWithoutConfirmation = false;
            _localValue = _getModuleValue();
          });
          context.read<IoTModulesBloc>().add(
            UpdateActuator(module: widget.module, value: commandValue),
          );
          return;
        }

        setState(() {
          _isDragging = false;
          _isPending = true;
          _timedOutWithoutConfirmation = false;
          _pendingValue = commandValue.toDouble();
          _localValue = commandValue.toDouble();
        });
        context.read<IoTModulesBloc>().add(
          UpdateActuator(module: widget.module, value: commandValue),
        );
        _startPendingTimeout();
      },
    );
  }
}
