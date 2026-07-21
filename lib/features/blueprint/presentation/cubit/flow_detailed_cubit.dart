import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/domain/entities/flow_metadata.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/entities/flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/usecases/get_flow_detailed.dart';

part 'flow_detailed_state.dart';

class FlowDetailedCubit extends Cubit<FlowDetailedState> {
  final GetFlowDetailed _getFlowDetailed;

  FlowDetailedCubit(this._getFlowDetailed) : super(FlowDetailedInitial());

  Future<void> loadFlow(FlowMetadata flow) async {
    emit(FlowDetailedLoading(flow));

    final result = await _getFlowDetailed(
      GetFlowDetailedParams(flowId: flow.id),
    );

    result.fold(
      (failure) {
        AppLogger.e('Flow details failed to load');
        emit(FlowDetailedError(flow: flow, message: failure.message));
      },
      (detailed) {
        emit(FlowDetailedLoaded(flow: flow, detailed: detailed));
      },
    );
  }

  Future<void> refresh() async {
    final current = state;
    if (current is FlowDetailedLoading) {
      return;
    }

    if (current is FlowDetailedLoaded) {
      await loadFlow(current.flow);
      return;
    }

    if (current is FlowDetailedError) {
      await loadFlow(current.flow);
    }
  }
}
