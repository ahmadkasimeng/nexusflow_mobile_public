part of 'dashboard_cubit.dart';

sealed class DashboardState {}

final class DashboardInitial extends DashboardState {}

final class DashboardTabChanged extends DashboardState {
  final int index;
  DashboardTabChanged(this.index);
}

final class DashboardFlowSelected extends DashboardState {
  final FlowMetadata flow;
  DashboardFlowSelected(this.flow);
}
