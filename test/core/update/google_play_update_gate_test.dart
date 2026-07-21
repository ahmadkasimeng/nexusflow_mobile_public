import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/core/update/google_play_update_gate.dart';
import 'package:package_info_plus/package_info_plus.dart';

class FakeNativeInAppUpdateClient implements NativeInAppUpdateClient {
  NativeAppUpdateInfo? updateInfo;
  Object? checkError;
  ImmediateUpdateLaunchResult immediateResult =
      ImmediateUpdateLaunchResult.success;
  int checkCalls = 0;
  int immediateCalls = 0;

  @override
  Future<NativeAppUpdateInfo> checkForUpdate() async {
    checkCalls += 1;
    final error = checkError;
    if (error != null) throw error;
    return updateInfo ??
        const NativeAppUpdateInfo(
          updateAvailable: false,
          updateInProgress: false,
          immediateUpdateAllowed: false,
        );
  }

  @override
  Future<ImmediateUpdateLaunchResult> performImmediateUpdate() async {
    immediateCalls += 1;
    return immediateResult;
  }
}

class FakeAppStoreLauncher implements AppStoreLauncher {
  String? openedPackageName;
  bool result = true;

  @override
  Future<bool> openGooglePlayListing(String packageName) async {
    openedPackageName = packageName;
    return result;
  }
}

void main() {
  PackageInfo packageInfo({String? installerStore}) {
    return PackageInfo(
      appName: 'NexusFlow',
      packageName: 'com.akdevworks.nexusflow',
      version: '1.0.0',
      buildNumber: '16',
      installerStore: installerStore,
    );
  }

  GooglePlayUpdateGate gate({
    required PackageInfo packageInfo,
    required FakeNativeInAppUpdateClient client,
    required FakeAppStoreLauncher launcher,
  }) {
    return GooglePlayUpdateGate(
      packageInfo: packageInfo,
      inAppUpdateClient: client,
      storeLauncher: launcher,
      isAndroid: true,
    );
  }

  group('GooglePlayUpdateGate', () {
    late FakeNativeInAppUpdateClient client;
    late FakeAppStoreLauncher launcher;

    setUp(() {
      client = FakeNativeInAppUpdateClient();
      launcher = FakeAppStoreLauncher();
    });

    test('skips Play update checks for sideloaded installs', () async {
      final updateGate = gate(
        packageInfo: packageInfo(installerStore: null),
        client: client,
        launcher: launcher,
      );

      final result = await updateGate.check();

      expect(result.status, GooglePlayUpdateGateStatus.skipped);
      expect(result.installedFromGooglePlay, false);
      expect(client.checkCalls, 0);
    });

    test('allows startup when Google Play reports no update', () async {
      final updateGate = gate(
        packageInfo: packageInfo(installerStore: googlePlayInstallerPackage),
        client: client,
        launcher: launcher,
      );

      final result = await updateGate.check();

      expect(result.status, GooglePlayUpdateGateStatus.upToDate);
      expect(result.shouldBlock, false);
      expect(client.checkCalls, 1);
    });

    test(
      'blocks startup when Google Play reports an immediate update',
      () async {
        client.updateInfo = const NativeAppUpdateInfo(
          updateAvailable: true,
          updateInProgress: false,
          immediateUpdateAllowed: true,
          availableVersionCode: 17,
        );
        final updateGate = gate(
          packageInfo: packageInfo(installerStore: googlePlayInstallerPackage),
          client: client,
          launcher: launcher,
        );

        final result = await updateGate.check();

        expect(result.status, GooglePlayUpdateGateStatus.required);
        expect(result.shouldBlock, true);
        expect(result.canStartImmediateUpdate, true);
        expect(result.availableVersionCode, 17);
      },
    );

    test('keeps blocking if Play update check fails', () async {
      client.checkError = Exception('network down');
      final updateGate = gate(
        packageInfo: packageInfo(installerStore: googlePlayInstallerPackage),
        client: client,
        launcher: launcher,
      );

      final result = await updateGate.check();

      expect(result.status, GooglePlayUpdateGateStatus.checkFailed);
      expect(result.shouldBlock, true);
      expect(result.message, contains('network down'));
    });

    test('forwards immediate update and store launch actions', () async {
      client.immediateResult = ImmediateUpdateLaunchResult.userDenied;
      final updateGate = gate(
        packageInfo: packageInfo(installerStore: googlePlayInstallerPackage),
        client: client,
        launcher: launcher,
      );

      final immediateResult = await updateGate.performImmediateUpdate();
      final storeResult = await updateGate.openStoreListing();

      expect(immediateResult, ImmediateUpdateLaunchResult.userDenied);
      expect(client.immediateCalls, 1);
      expect(storeResult, true);
      expect(launcher.openedPackageName, 'com.akdevworks.nexusflow');
    });
  });
}
