import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_color.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/chart_view.dart';

class IotChartSeriesDefinition {
  final String id;
  final String title;
  final String? subtitle;
  final IoTChartType chartType;
  final List<String> valueKeys;
  final Color color;
  final IconData icon;
  final double? minY;
  final double? maxY;
  final String? unit;
  final ChartValueFormatter? valueFormatter;

  const IotChartSeriesDefinition({
    required this.id,
    required this.title,
    required this.chartType,
    required this.valueKeys,
    required this.color,
    required this.icon,
    this.subtitle,
    this.minY,
    this.maxY,
    this.unit,
    this.valueFormatter,
  });

  String storageKey(IoTModule module) => chartStorageKeyFor(module, id);

  ChartDataPoint? dataPointFrom(Map<String, dynamic> payload) {
    final value = _readNumericValue(payload, valueKeys);
    if (value == null) return null;

    return ChartDataPoint(time: _readReceivedAt(payload), value: value);
  }

  ChartConfiguration configuration({double height = 150}) {
    return ChartConfiguration(
      title: title,
      subtitle: subtitle,
      type: chartType,
      icon: icon,
      lineColor: color,
      minY: minY,
      maxY: maxY,
      height: height,
      yDivisions: chartType == IoTChartType.step ? 1 : 4,
      valueFormatter: valueFormatter,
    );
  }
}

String chartStorageKeyFor(IoTModule module, String seriesId) {
  return '${module.id}::$seriesId';
}

List<IotChartSeriesDefinition> iotChartSeriesDefinitionsForModule(
  IoTModule module,
) {
  switch (module.entityType) {
    case IoTEntityType.dht11:
    case IoTEntityType.dht22:
      return [
        const IotChartSeriesDefinition(
          id: 'temperature',
          title: 'Temperature',
          chartType: IoTChartType.spline,
          valueKeys: ['temperature'],
          color: Color(0xFFFF6B6B),
          icon: Icons.device_thermostat_rounded,
          unit: 'C',
          valueFormatter: _formatTemperatureValue,
        ),
        const IotChartSeriesDefinition(
          id: 'humidity',
          title: 'Humidity',
          chartType: IoTChartType.spline,
          valueKeys: ['humidity'],
          color: AppPallete.cyan,
          icon: Icons.water_drop_outlined,
          minY: 0,
          maxY: 100,
          unit: '%',
          valueFormatter: _formatHumidityValue,
        ),
      ];
    case IoTEntityType.pirSensor:
      return [
        _digitalSeries(
          id: 'motion',
          title: 'Motion History',
          subtitle: _pinSubtitle(module.pin),
          valueKeys: const ['motion', 'result'],
          icon: Icons.sensors_rounded,
        ),
      ];
    case IoTEntityType.soilSensor:
      return _multiInputSeries(
        module,
        analogTitle: 'Moisture Analog',
        digitalTitle: 'Moisture Digital',
        icon: Icons.grass_rounded,
      );
    case IoTEntityType.rainSensor:
      return _multiInputSeries(
        module,
        analogTitle: 'Rain Analog',
        digitalTitle: 'Rain Digital',
        icon: Icons.water_drop_rounded,
      );
    case IoTEntityType.mq2Sensor:
      return _multiInputSeries(
        module,
        analogTitle: 'Gas Analog',
        digitalTitle: 'Gas Digital',
        icon: Icons.local_fire_department_rounded,
      );
    case IoTEntityType.ultrasonicSensor:
      return [
        IotChartSeriesDefinition(
          id: 'distance',
          title: 'Distance',
          subtitle: _pinPairSubtitle(module.triggerPin, module.echoPin),
          chartType: IoTChartType.spline,
          valueKeys: const ['distance_cm', 'value'],
          color: AppPallete.cyan,
          icon: Icons.straighten_rounded,
          minY: 0,
          maxY: 400,
          unit: 'cm',
          valueFormatter: (value) => '${value.toStringAsFixed(1)} cm',
        ),
      ];
    case IoTEntityType.analogInput:
      return [
        _analogSeries(
          id: 'analog',
          title: 'Analog Input',
          subtitle: _pinSubtitle(module.pin ?? module.analogPin),
          valueKeys: const ['analog', 'raw'],
          icon: Icons.show_chart_rounded,
        ),
      ];
    case IoTEntityType.digitalInput:
    case IoTEntityType.digitalInputPullup:
      return [
        _digitalSeries(
          id: 'digital',
          title: 'Digital Input',
          subtitle: _pinSubtitle(module.pin ?? module.digitalPin),
          valueKeys: const ['digital', 'result'],
          icon: Icons.timeline_rounded,
        ),
      ];
    case IoTEntityType.ledOutput:
    case IoTEntityType.digitalOutput:
      return [
        _digitalSeries(
          id: 'state',
          title: 'Output State',
          subtitle: _pinSubtitle(module.pin),
          valueKeys: const ['result'],
          icon: Icons.timeline_rounded,
        ),
      ];
    case IoTEntityType.dacOutput:
      return [
        _levelSeries(
          id: 'level',
          title: 'DAC Output',
          subtitle: _pinSubtitle(module.pin),
          icon: Icons.show_chart_rounded,
        ),
      ];
    case IoTEntityType.pwmOutput:
      return [
        _levelSeries(
          id: 'level',
          title: 'PWM Output',
          subtitle: _pinSubtitle(module.pin),
          icon: Icons.show_chart_rounded,
        ),
      ];
    case IoTEntityType.servoMotor:
      return [
        IotChartSeriesDefinition(
          id: 'angle',
          title: 'Servo Position',
          subtitle: _pinSubtitle(module.pin),
          chartType: IoTChartType.spline,
          valueKeys: const ['result', 'angle'],
          color: AppPallete.cyan,
          icon: Icons.rotate_right_rounded,
          minY: 0,
          maxY: 180,
          unit: 'deg',
          valueFormatter: (value) => '${value.round()} deg',
        ),
      ];
    case IoTEntityType.flowBridgeIn:
    case IoTEntityType.flowBridgeOut:
    case IoTEntityType.logicFunction:
    case IoTEntityType.unknown:
      return const [];
  }
}

IotChartSeriesDefinition? iotChartSeriesDefinitionForModule(
  IoTModule module,
  String id,
) {
  for (final definition in iotChartSeriesDefinitionsForModule(module)) {
    if (definition.id == id) return definition;
  }
  return null;
}

List<IotChartSeriesDefinition> _multiInputSeries(
  IoTModule module, {
  required String analogTitle,
  required String digitalTitle,
  required IconData icon,
}) {
  final definitions = <IotChartSeriesDefinition>[];
  if (module.isAnalog ?? true) {
    definitions.add(
      _analogSeries(
        id: 'analog',
        title: analogTitle,
        subtitle: _pinSubtitle(module.analogPin),
        valueKeys: const ['analog', 'raw'],
        icon: icon,
      ),
    );
  }
  if (module.isDigital ?? true) {
    definitions.add(
      _digitalSeries(
        id: 'digital',
        title: digitalTitle,
        subtitle: _pinSubtitle(module.digitalPin),
        valueKeys: const ['digital', 'result'],
        icon: icon,
      ),
    );
  }
  return definitions;
}

IotChartSeriesDefinition _analogSeries({
  required String id,
  required String title,
  required List<String> valueKeys,
  required IconData icon,
  String? subtitle,
}) {
  return IotChartSeriesDefinition(
    id: id,
    title: title,
    subtitle: subtitle,
    chartType: IoTChartType.spline,
    valueKeys: valueKeys,
    color: AppPallete.cyan,
    icon: icon,
    minY: 0,
    maxY: 4095,
  );
}

IotChartSeriesDefinition _digitalSeries({
  required String id,
  required String title,
  required List<String> valueKeys,
  required IconData icon,
  String? subtitle,
}) {
  return IotChartSeriesDefinition(
    id: id,
    title: title,
    subtitle: subtitle,
    chartType: IoTChartType.step,
    valueKeys: valueKeys,
    color: AppPallete.green,
    icon: icon,
    minY: 0,
    maxY: 1,
    valueFormatter: (value) => value.round().toString(),
  );
}

IotChartSeriesDefinition _levelSeries({
  required String id,
  required String title,
  required String? subtitle,
  required IconData icon,
}) {
  return IotChartSeriesDefinition(
    id: id,
    title: title,
    subtitle: subtitle,
    chartType: IoTChartType.spline,
    valueKeys: const ['result'],
    color: AppPallete.cyan,
    icon: icon,
    minY: 0,
    maxY: 255,
  );
}

double? _readNumericValue(Map<String, dynamic> payload, List<String> keys) {
  for (final key in keys) {
    if (!payload.containsKey(key)) continue;
    final rawValue = payload[key];
    if (rawValue is bool) return rawValue ? 1 : 0;
    if (rawValue is num) return rawValue.toDouble();
    if (rawValue is String) {
      final parsed = double.tryParse(rawValue);
      if (parsed != null) return parsed;
    }
  }
  return null;
}

DateTime _readReceivedAt(Map<String, dynamic> payload) {
  final rawReceivedAt = payload['__receivedAt']?.toString();
  if (rawReceivedAt == null) return DateTime.now();
  return DateTime.tryParse(rawReceivedAt) ?? DateTime.now();
}

String? _pinSubtitle(int? pin) {
  if (pin == null) return null;
  return 'Pin $pin';
}

String? _pinPairSubtitle(int? firstPin, int? secondPin) {
  if (firstPin == null && secondPin == null) return null;
  if (firstPin == null) return 'Echo pin $secondPin';
  if (secondPin == null) return 'Trigger pin $firstPin';
  return 'Trig $firstPin / Echo $secondPin';
}

String _formatTemperatureValue(double value) => '${value.toStringAsFixed(1)} C';

String _formatHumidityValue(double value) => '${value.toStringAsFixed(0)}%';
