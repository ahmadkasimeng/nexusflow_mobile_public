import 'package:flutter_test/flutter_test.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/ap_provisioning_cubit.dart';

void main() {
  group('ApProvisioningCubit access point password validation', () {
    test('requires a WPA-length device-specific password', () {
      expect(
        ApProvisioningCubit.validateAccessPointPassword('1234567'),
        isNotNull,
      );
      expect(
        ApProvisioningCubit.validateAccessPointPassword('12345678'),
        isNull,
      );
      expect(ApProvisioningCubit.validateAccessPointPassword('x' * 63), isNull);
      expect(
        ApProvisioningCubit.validateAccessPointPassword('x' * 64),
        isNotNull,
      );
    });
  });
}
