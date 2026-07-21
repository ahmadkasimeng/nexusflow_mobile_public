import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/core/notifications/domain/facades/iot_module_notification_settings_facade.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/module_alert_reading.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_settings/alert_settings_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/widgets/alert_settings/alert_settings_sheet.dart';

class IotModuleNotificationSettingsFacadeImpl
    implements IotModuleNotificationSettingsFacade {
  const IotModuleNotificationSettingsFacadeImpl({
    required AlertSettingsCubit Function() createCubit,
  }) : _createCubit = createCubit;

  final AlertSettingsCubit Function() _createCubit;

  @override
  bool supports(IotModuleAlertSettingsTarget target) {
    return ModuleAlertCapabilities.supportsModuleId(target.moduleId);
  }

  @override
  Future<void> showSettings(
    BuildContext context, {
    required IotModuleAlertSettingsTarget target,
  }) async {
    if (!supports(target)) return;

    if (!target.hasNodeId) {
      return showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => _MissingNodeIdSheet(target: target),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider(
        create: (_) => _createCubit()..load(target),
        child: IotModuleAlertSettingsSheet(target: target),
      ),
    );
  }
}

class _MissingNodeIdSheet extends StatelessWidget {
  const _MissingNodeIdSheet({required this.target});

  final IotModuleAlertSettingsTarget target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: warningColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.warning_amber_rounded, color: warningColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Notification settings unavailable',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${target.moduleName} is missing a node id, so alert rules cannot be linked to this module yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
