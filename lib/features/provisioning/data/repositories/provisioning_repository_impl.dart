import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:nexusflow_mobile/core/error/failure.dart';
import 'package:nexusflow_mobile/core/error/server_exception.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/esp32_provisioning_data_source.dart';
import 'package:nexusflow_mobile/features/provisioning/data/datasources/provisioning_backend_data_source.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/device_registration_code.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/repositories/provisioning_repository.dart';
import 'package:permission_handler/permission_handler.dart';

class ProvisioningRepositoryImpl implements ProvisioningRepository {
  final ProvisioningBackendDataSource backendDataSource;
  final Esp32ProvisioningDataSource esp32DataSource;
  final NetworkInfo networkInfo;

  ProvisioningRepositoryImpl(
    this.backendDataSource,
    this.esp32DataSource,
    this.networkInfo,
  );

  @override
  Future<Either<Failure, String?>> getCurrentWifiSSID() async {
    try {
      if (Platform.isAndroid) {
        // On Android, Location permission is needed to get SSID
        var status = await Permission.location.status;
        if (status.isDenied ||
            status.isRestricted ||
            status.isPermanentlyDenied) {
          status = await Permission.location.request();
        }
        if (!status.isGranted) {
          return Left(
            Failure("Location permission required to detect Wi-Fi name"),
          );
        }
      }

      final wifiName = await networkInfo.getWifiName();
      // Remove quotes if present (Android often returns "SSID")
      final cleanName = wifiName?.replaceAll('"', '');
      return Right(cleanName);
    } catch (e) {
      return Left(Failure("Failed to get Wi-Fi Name: ${e.toString()}"));
    }
  }

  @override
  Future<Either<Failure, DeviceRegistrationCode>>
  getDeviceRegistrationCode() async {
    try {
      final registrationCode = await backendDataSource
          .getDeviceRegistrationCode();
      return Right(registrationCode);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, ManualDeviceRegistration>> registerDeviceManually({
    required String macAddress,
    required String mqttPass,
    String? name,
  }) async {
    try {
      final registration = await backendDataSource.registerDeviceManually(
        macAddress: macAddress,
        mqttPass: mqttPass,
        name: name,
      );
      return Right(registration);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> provisionDevice({
    required String ssid,
    required String password,
    required String code,
    required String espName,
    required String backendUrl,
    required String mqttServer,
    required int mqttPort,
    required bool mqttUseTls,
  }) async {
    try {
      await esp32DataSource.provisionDevice(
        ssid: ssid,
        password: password,
        code: code,
        espName: espName,
        backendUrl: backendUrl,
        mqttServer: mqttServer,
        mqttPort: mqttPort,
        mqttUseTls: mqttUseTls,
      );
      return const Right(null);
    } on ServerException catch (e) {
      return Left(Failure(e.message));
    }
  }
}
