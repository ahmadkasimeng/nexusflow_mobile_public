import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/notifications/data/datasources/push_device_registration_remote_data_source.dart';
import 'package:nexusflow_mobile/core/notifications/data/models/push_device_registration_request_model.dart';
import 'package:nexusflow_mobile/core/notifications/data/repositories/push_device_registration_repository_impl.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_device_registration.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/push_device_registration_cancellation.dart';

void main() {
  test('session cancellation reaches the active Dio registration', () async {
    final remote = _CancellableRegistrationRemoteDataSource();
    final repository = PushDeviceRegistrationRepositoryImpl(remote);
    final cancellation = PushDeviceRegistrationCancellation();
    const registration = PushDeviceRegistration(
      deviceId: 'device-id',
      platform: 'android',
      fcmToken: 'fcm-token',
      appVersion: '1.0.0',
      locale: 'en-US',
    );

    final resultFuture = repository.registerDevice(
      registration,
      cancellation: cancellation,
    );
    await remote.started.future;
    cancellation.cancel();
    final result = await resultFuture;

    expect(remote.cancelToken?.isCancelled, isTrue);
    expect(result.isLeft(), isTrue);
  });
}

class _CancellableRegistrationRemoteDataSource
    implements PushDeviceRegistrationRemoteDataSource {
  final Completer<void> started = Completer<void>();
  CancelToken? cancelToken;

  @override
  Future<void> registerDevice(
    PushDeviceRegistrationRequestModel request, {
    CancelToken? cancelToken,
  }) async {
    this.cancelToken = cancelToken;
    started.complete();
    await cancelToken!.whenCancel;
    throw const PushDeviceRegistrationCancelledException();
  }
}
