part of 'flow_detailed_cubit.dart';

sealed class FlowDetailedState {}

final class FlowDetailedInitial extends FlowDetailedState {}

final class FlowDetailedLoading extends FlowDetailedState {
  final FlowMetadata flow;

  FlowDetailedLoading(this.flow);
}

final class FlowDetailedLoaded extends FlowDetailedState {
  final FlowMetadata flow;
  final FlowDetailed detailed;

  FlowDetailedLoaded({required this.flow, required this.detailed});
}

final class FlowDetailedError extends FlowDetailedState {
  final FlowMetadata flow;
  final String message;

  FlowDetailedError({required this.flow, required this.message});
}
