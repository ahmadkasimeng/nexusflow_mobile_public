import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/pagination/paginated_result.dart';
import 'package:nexusflow_mobile/core/pagination/pagination_query.dart';
import 'package:nexusflow_mobile/core/usecase/usecase.dart';
import 'package:nexusflow_mobile/features/devices/domain/entity/device_entity.dart';

import '../repositories/device_repository.dart';

class GetDevices implements UseCase<PaginatedResult<Device>, GetDevicesParams> {
  final DeviceRepository repository;

  GetDevices(this.repository);

  @override
  Future<Either<Failure, PaginatedResult<Device>>> call(
    GetDevicesParams params,
  ) async {
    return await repository.getDevicesPage(
      PaginationQuery(
        page: params.page,
        limit: params.limit,
        search: params.search,
      ),
    );
  }
}

class GetDevicesParams extends Equatable {
  final int page;
  final int limit;
  final String? search;

  const GetDevicesParams({
    required this.page,
    required this.limit,
    this.search,
  });

  @override
  List<Object?> get props => [page, limit, search];
}
