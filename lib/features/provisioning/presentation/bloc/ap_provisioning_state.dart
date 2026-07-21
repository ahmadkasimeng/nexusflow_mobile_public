part of 'ap_provisioning_cubit.dart';

sealed class ApProvisioningState {}

final class ApProvisioningInitial extends ApProvisioningState {}

final class ApProvisioningLoading extends ApProvisioningState {}

final class ApProvisioningWifiDisconnected extends ApProvisioningState {
  final String? currentSsid;
  ApProvisioningWifiDisconnected({this.currentSsid});
}

final class ApProvisioningWifiConnected extends ApProvisioningState {
  final String ssid;
  ApProvisioningWifiConnected(this.ssid);
}

final class ApProvisioningSuccess extends ApProvisioningState {}

final class ApProvisioningFailure extends ApProvisioningState {
  final String error;
  ApProvisioningFailure(this.error);
}
