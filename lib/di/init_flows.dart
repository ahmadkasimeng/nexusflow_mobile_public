import 'package:get_it/get_it.dart';
import 'package:nexusflow_mobile/core/data/datasources/flows_remote_data_source.dart';
import 'package:nexusflow_mobile/core/data/repositories/flows_repository_impl.dart';
import 'package:nexusflow_mobile/core/domain/repositories/flows_repository.dart';
import 'package:nexusflow_mobile/core/flows/bloc/flows_cubit.dart';

void initFlows(GetIt serviceLocator) {
  serviceLocator
    ..registerLazySingleton<FlowsRemoteDataSource>(
      () => FlowsRemoteDataSourceImpl(serviceLocator()),
    )
    ..registerLazySingleton<FlowsRepository>(
      () => FlowsRepositoryImpl(serviceLocator()),
    )
    ..registerLazySingleton(() => FlowsCubit(serviceLocator()));
}
