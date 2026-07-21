import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/features/blueprint/data/datasources/flow_detailed_remote_data_source.dart';
import 'package:nexusflow_mobile/features/blueprint/data/repositories/flow_detailed_repository_impl.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/repositories/flow_detailed_repository.dart';
import 'package:nexusflow_mobile/features/blueprint/domain/usecases/get_flow_detailed.dart';
import 'package:nexusflow_mobile/features/blueprint/presentation/cubit/flow_detailed_cubit.dart';

void initBlueprint(GetIt serviceLocator) {
  serviceLocator
    ..registerFactory<FlowDetailedRemoteDataSource>(
      () => FlowDetailedRemoteDataSourceImpl(serviceLocator<Dio>()),
    )
    ..registerFactory<FlowDetailedRepository>(
      () => FlowDetailedRepositoryImpl(remoteDataSource: serviceLocator()),
    )
    ..registerFactory(() => GetFlowDetailed(serviceLocator()))
    ..registerFactory(() => FlowDetailedCubit(serviceLocator()));
}
