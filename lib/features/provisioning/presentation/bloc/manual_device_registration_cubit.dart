import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/usecases/provisioning_usecases.dart';

part 'manual_device_registration_state.dart';

class ManualDeviceRegistrationCubit
    extends Cubit<ManualDeviceRegistrationState> {
  ManualDeviceRegistrationCubit({
    required RegisterDeviceManually registerDeviceManually,
  }) : _registerDeviceManually = registerDeviceManually,
       super(const ManualDeviceRegistrationInitial());

  final RegisterDeviceManually _registerDeviceManually;

  Future<void> register({
    required String macAddress,
    required String mqttPass,
    String? name,
  }) async {
    emit(const ManualDeviceRegistrationLoading());

    final result = await _registerDeviceManually(
      RegisterDeviceManuallyParams(
        macAddress: macAddress,
        mqttPass: mqttPass,
        name: name,
      ),
    );

    result.fold(
      (failure) {
        AppLogger.e('Manual device registration failed');
        emit(ManualDeviceRegistrationFailure(failure.message));
      },
      (registration) {
        AppLogger.i('Manual device registration succeeded');
        emit(
          ManualDeviceRegistrationSuccess(
            registration: registration,
            mqttPass: mqttPass,
          ),
        );
      },
    );
  }

  void reset() {
    emit(const ManualDeviceRegistrationInitial());
  }
}
