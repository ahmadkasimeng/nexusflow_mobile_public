import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';

part 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit() : super(DashboardInitial());

  int _selectedIndex = 0;
  int get selectedIndex => _selectedIndex;

  FlowMetadata? _selectedFlow;
  FlowMetadata? get selectedFlow => _selectedFlow;

  void changeTab(int index) {
    AppLogger.d("DashboardCubit: Changing tab to $index");
    _selectedIndex = index;
    _selectedFlow = null;
    emit(DashboardTabChanged(_selectedIndex));
  }

  void selectFlow(FlowMetadata flow) {
    AppLogger.d('DashboardCubit: Selected a flow');
    _selectedFlow = flow;
    emit(DashboardFlowSelected(flow));
  }

  void clearSelectedFlow() {
    AppLogger.d("DashboardCubit: Clearing selected flow");
    _selectedFlow = null;
    emit(DashboardTabChanged(_selectedIndex));
  }
}
