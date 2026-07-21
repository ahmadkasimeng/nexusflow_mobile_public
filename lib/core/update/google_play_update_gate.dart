import 'dart:io';

import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const googlePlayInstallerPackage = 'com.android.vending';

enum GooglePlayUpdateGateStatus { skipped, upToDate, required, checkFailed }

enum ImmediateUpdateLaunchResult { success, userDenied, failed }

class GooglePlayUpdateGateResult {
  const GooglePlayUpdateGateResult._({
    required this.status,
    required this.installedFromGooglePlay,
    this.availableVersionCode,
    this.canStartImmediateUpdate = false,
    this.message,
  });

  const GooglePlayUpdateGateResult.skipped({
    required bool installedFromGooglePlay,
  }) : this._(
         status: GooglePlayUpdateGateStatus.skipped,
         installedFromGooglePlay: installedFromGooglePlay,
       );

  const GooglePlayUpdateGateResult.upToDate()
    : this._(
        status: GooglePlayUpdateGateStatus.upToDate,
        installedFromGooglePlay: true,
      );

  const GooglePlayUpdateGateResult.required({
    required bool canStartImmediateUpdate,
    int? availableVersionCode,
  }) : this._(
         status: GooglePlayUpdateGateStatus.required,
         installedFromGooglePlay: true,
         canStartImmediateUpdate: canStartImmediateUpdate,
         availableVersionCode: availableVersionCode,
       );

  const GooglePlayUpdateGateResult.checkFailed({String? message})
    : this._(
        status: GooglePlayUpdateGateStatus.checkFailed,
        installedFromGooglePlay: true,
        message: message,
      );

  final GooglePlayUpdateGateStatus status;
  final bool installedFromGooglePlay;
  final int? availableVersionCode;
  final bool canStartImmediateUpdate;
  final String? message;

  bool get shouldBlock =>
      status == GooglePlayUpdateGateStatus.required ||
      status == GooglePlayUpdateGateStatus.checkFailed;
}

class NativeAppUpdateInfo {
  const NativeAppUpdateInfo({
    required this.updateAvailable,
    required this.updateInProgress,
    required this.immediateUpdateAllowed,
    this.availableVersionCode,
  });

  final bool updateAvailable;
  final bool updateInProgress;
  final bool immediateUpdateAllowed;
  final int? availableVersionCode;

  bool get requiresUpdate => updateAvailable || updateInProgress;
}

abstract class NativeInAppUpdateClient {
  Future<NativeAppUpdateInfo> checkForUpdate();
  Future<ImmediateUpdateLaunchResult> performImmediateUpdate();
}

class InAppUpdatePluginClient implements NativeInAppUpdateClient {
  @override
  Future<NativeAppUpdateInfo> checkForUpdate() async {
    final info = await InAppUpdate.checkForUpdate();
    return NativeAppUpdateInfo(
      updateAvailable:
          info.updateAvailability == UpdateAvailability.updateAvailable,
      updateInProgress:
          info.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress,
      immediateUpdateAllowed: info.immediateUpdateAllowed,
      availableVersionCode: info.availableVersionCode,
    );
  }

  @override
  Future<ImmediateUpdateLaunchResult> performImmediateUpdate() async {
    try {
      final result = await InAppUpdate.performImmediateUpdate();
      return switch (result) {
        AppUpdateResult.success => ImmediateUpdateLaunchResult.success,
        AppUpdateResult.userDeniedUpdate =>
          ImmediateUpdateLaunchResult.userDenied,
        AppUpdateResult.inAppUpdateFailed => ImmediateUpdateLaunchResult.failed,
      };
    } catch (_) {
      return ImmediateUpdateLaunchResult.failed;
    }
  }
}

abstract class AppStoreLauncher {
  Future<bool> openGooglePlayListing(String packageName);
}

class UrlLauncherAppStoreLauncher implements AppStoreLauncher {
  @override
  Future<bool> openGooglePlayListing(String packageName) async {
    final marketUri = Uri.parse('market://details?id=$packageName');
    final webUri = Uri.parse(
      'https://play.google.com/store/apps/details?id=$packageName',
    );

    try {
      if (await launchUrl(marketUri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {
      // Fall back to the browser URL below.
    }

    try {
      return launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

class GooglePlayUpdateGate {
  GooglePlayUpdateGate({
    required PackageInfo packageInfo,
    required NativeInAppUpdateClient inAppUpdateClient,
    required AppStoreLauncher storeLauncher,
    bool? isAndroid,
  }) : _packageInfo = packageInfo,
       _inAppUpdateClient = inAppUpdateClient,
       _storeLauncher = storeLauncher,
       _isAndroid = isAndroid ?? Platform.isAndroid;

  final PackageInfo _packageInfo;
  final NativeInAppUpdateClient _inAppUpdateClient;
  final AppStoreLauncher _storeLauncher;
  final bool _isAndroid;

  bool get installedFromGooglePlay =>
      _isAndroid && _packageInfo.installerStore == googlePlayInstallerPackage;

  Future<GooglePlayUpdateGateResult> check() async {
    if (!installedFromGooglePlay) {
      return GooglePlayUpdateGateResult.skipped(
        installedFromGooglePlay: installedFromGooglePlay,
      );
    }

    try {
      final updateInfo = await _inAppUpdateClient.checkForUpdate();
      if (!updateInfo.requiresUpdate) {
        return const GooglePlayUpdateGateResult.upToDate();
      }

      return GooglePlayUpdateGateResult.required(
        canStartImmediateUpdate:
            updateInfo.immediateUpdateAllowed || updateInfo.updateInProgress,
        availableVersionCode: updateInfo.availableVersionCode,
      );
    } catch (error) {
      return GooglePlayUpdateGateResult.checkFailed(message: error.toString());
    }
  }

  Future<ImmediateUpdateLaunchResult> performImmediateUpdate() {
    return _inAppUpdateClient.performImmediateUpdate();
  }

  Future<bool> openStoreListing() {
    return _storeLauncher.openGooglePlayListing(_packageInfo.packageName);
  }
}
