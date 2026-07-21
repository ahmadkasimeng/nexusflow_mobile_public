import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/bloc/iot_modules/iot_modules_bloc.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/models/iot_chart_series_definition.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/chart_view.dart';

class IotChartToggleButton extends StatelessWidget {
  final bool isSelected;
  final VoidCallback onPressed;
  final String tooltip;

  const IotChartToggleButton({
    super.key,
    required this.isSelected,
    required this.onPressed,
    this.tooltip = 'Toggle chart',
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      style: IconButton.styleFrom(
        foregroundColor: isSelected
            ? colorScheme.primary
            : colorScheme.onSurfaceVariant,
        backgroundColor: isSelected
            ? colorScheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        minimumSize: const Size(32, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.show_chart_rounded),
    );
  }
}

class IotChartVisibilityCubit extends Cubit<Set<String>> {
  IotChartVisibilityCubit() : super(const <String>{});

  void toggle(String chartKey, {String? exclusiveGroupKey}) {
    final isOpen = state.contains(chartKey);
    final next = Set<String>.of(state);

    if (exclusiveGroupKey != null) {
      next.removeWhere((key) => key.startsWith('$exclusiveGroupKey::'));
    }

    if (!isOpen) {
      next.add(chartKey);
    }

    emit(Set.unmodifiable(next));
  }

  void closeChart(String chartKey) {
    if (!state.contains(chartKey)) return;
    emit(Set.unmodifiable(Set<String>.of(state)..remove(chartKey)));
  }
}

String iotChartVisibilityGroupFor(IoTModule module) => module.id;

String iotChartVisibilityKeyFor(
  IoTModule module,
  List<IotChartSeriesDefinition> definitions,
) {
  if (definitions.length == 1) {
    return definitions.single.storageKey(module);
  }
  final seriesIds = definitions.map((definition) => definition.id).join('+');
  return '${module.id}::$seriesIds';
}

class IotChartVisibilityButton extends StatelessWidget {
  final String chartKey;
  final String groupKey;
  final String tooltip;

  const IotChartVisibilityButton({
    super.key,
    required this.chartKey,
    required this.groupKey,
    this.tooltip = 'Toggle chart',
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<IotChartVisibilityCubit, Set<String>, bool>(
      selector: (openCharts) => openCharts.contains(chartKey),
      builder: (context, isSelected) {
        return IotChartToggleButton(
          isSelected: isSelected,
          tooltip: tooltip,
          onPressed: () {
            context.read<IotChartVisibilityCubit>().toggle(
              chartKey,
              exclusiveGroupKey: groupKey,
            );
          },
        );
      },
    );
  }
}

class IotChartExpansion extends StatelessWidget {
  final bool isVisible;
  final Widget child;

  const IotChartExpansion({
    super.key,
    required this.isVisible,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.topCenter,
      child: isVisible
          ? Padding(padding: const EdgeInsets.only(top: 14), child: child)
          : const SizedBox.shrink(),
    );
  }
}

class IotChartVisibilityExpansion extends StatelessWidget {
  final String chartKey;
  final Widget child;

  const IotChartVisibilityExpansion({
    super.key,
    required this.chartKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<IotChartVisibilityCubit, Set<String>, bool>(
      selector: (openCharts) => openCharts.contains(chartKey),
      builder: (context, isVisible) {
        return IotChartExpansion(isVisible: isVisible, child: child);
      },
    );
  }
}

class IotModuleChartPanel extends StatelessWidget {
  final IoTModule module;
  final List<IotChartSeriesDefinition> definitions;
  final String? title;
  final double height;

  const IotModuleChartPanel({
    super.key,
    required this.module,
    required this.definitions,
    this.title,
    this.height = 150,
  });

  @override
  Widget build(BuildContext context) {
    if (definitions.isEmpty) return const SizedBox.shrink();

    return BlocSelector<IoTModulesBloc, IoTModulesState, _ChartHistoryView>(
      selector: (state) {
        if (state is! IoTModulesLoaded) {
          return _ChartHistoryView.empty(definitions.length);
        }
        return _ChartHistoryView(
          definitions
              .map(
                (definition) =>
                    state.chartHistory[definition.storageKey(module)] ??
                    const <ChartDataPoint>[],
              )
              .toList(growable: false),
        );
      },
      builder: (context, chartHistory) {
        if (definitions.length == 1) {
          final definition = definitions.single;
          final key = definition.storageKey(module);
          return ChartView(
            configuration: definition.configuration(height: height),
            points: chartHistory.pointsBySeries.first,
            onClear: () => _clearChart(context, [key]),
          );
        }

        final chartSeries = <ChartSeries>[];
        for (var index = 0; index < definitions.length; index++) {
          final definition = definitions[index];
          chartSeries.add(
            ChartSeries(
              label: definition.title,
              points: chartHistory.pointsBySeries[index],
              color: definition.color,
              unit: definition.unit,
              valueFormatter: definition.valueFormatter,
            ),
          );
        }
        final chartKeys = definitions
            .map((definition) => definition.storageKey(module))
            .toList(growable: false);
        final firstDefinition = definitions.first;

        return ChartView.multi(
          configuration: ChartConfiguration(
            title: title ?? module.name,
            type: firstDefinition.chartType,
            icon: firstDefinition.icon,
            lineColor: firstDefinition.color,
            height: height,
          ),
          series: chartSeries,
          onClear: () => _clearChart(context, chartKeys),
        );
      },
    );
  }

  void _clearChart(BuildContext context, List<String> chartKeys) {
    context.read<IoTModulesBloc>().add(ClearChartSeries(chartKeys: chartKeys));
  }
}

class _ChartHistoryView {
  final List<List<ChartDataPoint>> pointsBySeries;

  const _ChartHistoryView(this.pointsBySeries);

  factory _ChartHistoryView.empty(int seriesCount) {
    return _ChartHistoryView(
      List<List<ChartDataPoint>>.filled(
        seriesCount,
        const <ChartDataPoint>[],
        growable: false,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _ChartHistoryView) return false;
    if (pointsBySeries.length != other.pointsBySeries.length) return false;

    for (var index = 0; index < pointsBySeries.length; index++) {
      if (!identical(pointsBySeries[index], other.pointsBySeries[index])) {
        return false;
      }
    }

    return true;
  }

  @override
  int get hashCode => Object.hashAll(pointsBySeries.map(identityHashCode));
}
