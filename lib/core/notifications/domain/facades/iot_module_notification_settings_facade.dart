import 'package:flutter/widgets.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';

abstract interface class IotModuleNotificationSettingsFacade {
  bool supports(IotModuleAlertSettingsTarget target);

  Future<void> showSettings(
    BuildContext context, {
    required IotModuleAlertSettingsTarget target,
  });
}
