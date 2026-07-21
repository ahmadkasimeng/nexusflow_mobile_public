import 'package:flutter/material.dart';
import 'package:nexusflow_mobile/core/enums/iot_entity_type.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/core/notifications/domain/facades/iot_module_notification_settings_facade.dart';
import 'package:nexusflow_mobile/features/iot_modules/domain/entities/iot_module.dart';
import 'package:nexusflow_mobile/core/routes/flow_focus_target.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/alert_focus_highlight.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/analog_input_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/dac_slider_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/dht_sensor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/digital_input_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/flow_bridge_in_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/base/generic_output_switch_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/led_switch_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/mq2_sensor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/pir_sensor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/pwm_slider_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/rain_sensor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/servo_motor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/soil_sensor_card.dart';
import 'package:nexusflow_mobile/features/iot_modules/presentation/widgets/iot_modules_cards/ultrasonic_sensor_card.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class IotModuleWidget extends StatelessWidget {
  final IoTModule module;
  final String flowId;
  final bool flowNotificationsEnabled;
  final IotModuleNotificationSettingsFacade? notificationSettingsFacade;
  final FlowFocusTarget? focusTarget;

  const IotModuleWidget({
    super.key,
    required this.module,
    required this.flowId,
    required this.flowNotificationsEnabled,
    this.notificationSettingsFacade,
    this.focusTarget,
  });

  @override
  Widget build(BuildContext context) {
    final facade =
        notificationSettingsFacade ??
        serviceLocator<IotModuleNotificationSettingsFacade>();
    final target = IotModuleAlertSettingsTarget(
      flowId: flowId,
      nodeId: module.nodeId,
      moduleId: module.id,
      moduleName: module.name,
      entityType: module.entityType,
      flowNotificationsEnabled: flowNotificationsEnabled,
    );
    final VoidCallback? notificationLongPress = facade.supports(target)
        ? () {
            Feedback.forLongPress(context);
            facade.showSettings(context, target: target);
          }
        : null;

    final child = switch (module.entityType) {
      // --- Sensors ---
      IoTEntityType.dht11 || IoTEntityType.dht22 => DhtSensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.pirSensor => PirSensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.mq2Sensor => Mq2SensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.ultrasonicSensor => UltrasonicSensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.rainSensor => RainSensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.soilSensor => SoilSensorCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.analogInput => AnalogInputCard(
        module: module,
        onLongPress: notificationLongPress,
      ),
      IoTEntityType.digitalInput || IoTEntityType.digitalInputPullup =>
        DigitalInputCard(module: module, onLongPress: notificationLongPress),
      IoTEntityType.flowBridgeIn => FlowBridgeInCard(
        module: module,
        onLongPress: notificationLongPress,
      ),

      // --- Actuators ---
      IoTEntityType.ledOutput => LedSwitchCard(module: module),
      IoTEntityType.dacOutput => DacSliderCard(module: module),
      IoTEntityType.pwmOutput => PwmSliderCard(module: module),
      IoTEntityType.servoMotor => ServoMotorCard(module: module),
      IoTEntityType.digitalOutput => GenericOutputSwitchCard(module: module),

      IoTEntityType.logicFunction ||
      IoTEntityType.flowBridgeOut ||
      IoTEntityType.unknown => const SizedBox.shrink(),
    };
    final activeFocus = focusTarget;
    if (activeFocus == null) return child;

    return AlertFocusHighlight(
      active: true,
      notificationId: activeFocus.notificationId,
      severity: activeFocus.severity,
      moduleName: module.name,
      child: child,
    );
  }
}
