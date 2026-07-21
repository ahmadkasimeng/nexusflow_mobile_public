import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/dashboard_breadcrumb_header.dart';
import 'package:nexusflow_mobile/core/common/widgets/core_text_field.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/provisioning/domain/entities/manual_device_registration.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/manual_device_registration_cubit.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class ManualDeviceRegistrationScreen extends StatelessWidget {
  const ManualDeviceRegistrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => serviceLocator<ManualDeviceRegistrationCubit>(),
      child: const ManualDeviceRegistrationView(),
    );
  }
}

class ManualDeviceRegistrationView extends StatefulWidget {
  const ManualDeviceRegistrationView({super.key});

  @override
  State<ManualDeviceRegistrationView> createState() =>
      _ManualDeviceRegistrationViewState();
}

class _ManualDeviceRegistrationViewState
    extends State<ManualDeviceRegistrationView> {
  final _formKey = GlobalKey<FormState>();
  final _macController = TextEditingController();
  final _nameController = TextEditingController();
  final _mqttPassController = TextEditingController();

  static final _macRegex = RegExp(r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$');
  static final _mqttPassRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,}$',
  );

  @override
  void dispose() {
    _macController.dispose();
    _nameController.dispose();
    _mqttPassController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const DashboardBreadcrumbHeader(
          parentLabel: 'Devices',
          parentRoute: AppRoutes.devices,
          title: 'Manual Device Setup',
          icon: Icons.memory_outlined,
        ),
        Expanded(
          child:
              BlocConsumer<
                ManualDeviceRegistrationCubit,
                ManualDeviceRegistrationState
              >(
                listener: (context, state) {
                  if (state is ManualDeviceRegistrationFailure) {
                    CoreSnackBar.show(
                      context,
                      message: state.error,
                      level: SnackBarLevel.error,
                    );
                  } else if (state is ManualDeviceRegistrationSuccess) {
                    CoreSnackBar.show(
                      context,
                      message: 'Device registered successfully.',
                      level: SnackBarLevel.info,
                    );
                  }
                },
                builder: (context, state) {
                  if (state is ManualDeviceRegistrationSuccess) {
                    return _SuccessView(
                      registration: state.registration,
                      mqttPass: state.mqttPass,
                    );
                  }

                  return _buildForm(context, state);
                },
              ),
        ),
      ],
    );
  }

  Widget _buildForm(BuildContext context, ManualDeviceRegistrationState state) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final warningColor = appColors?.warning ?? colorScheme.tertiary;
    final isLoading = state is ManualDeviceRegistrationLoading;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.terminal, size: 80, color: warningColor),
            const SizedBox(height: 24),
            Text(
              'Register Manually',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Create the ESP32 in NexusFlow now, then copy the generated '
              'credentials into your firmware or serial setup later.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            CoreTextField(
              labelText: 'MAC Address',
              hintText: 'AA:BB:CC:DD:EE:FF',
              controller: _macController,
              keyboardType: TextInputType.text,
              prefixIcon: const Icon(Icons.memory),
              validator: (value) {
                final normalized = _normalizeMac(value ?? '');
                if (normalized.isEmpty) return 'Please enter the MAC address';
                if (!_macRegex.hasMatch(normalized)) {
                  return 'Use the format AA:BB:CC:DD:EE:FF';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'Device Name (Optional)',
              hintText: 'Living Room ESP32',
              controller: _nameController,
              prefixIcon: const Icon(Icons.label_outline),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.length > 100) {
                  return 'Device name must be 100 characters or less';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'MQTT Password',
              hintText: 'Use a strong device password',
              controller: _mqttPassController,
              isObscure: true,
              prefixIcon: const Icon(Icons.lock_outline),
              validator: (value) {
                final password = value ?? '';
                if (password.isEmpty) return 'Please enter an MQTT password';
                if (!_mqttPassRegex.hasMatch(password)) {
                  return 'Use 8+ chars with upper, lower, number, and symbol';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isLoading ? null : _generatePassword,
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: const Text('Generate strong password'),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: isLoading ? null : _submit,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Register Device'),
            ),
            const SizedBox(height: 16),
            Text(
              'This does not configure Wi-Fi on the ESP32. Use AP provisioning '
              'for phone-based setup, or copy the credentials after registration.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    final normalizedMac = _normalizeMac(_macController.text);
    _macController.value = TextEditingValue(
      text: normalizedMac,
      selection: TextSelection.collapsed(offset: normalizedMac.length),
    );

    if (!_formKey.currentState!.validate()) return;

    context.read<ManualDeviceRegistrationCubit>().register(
      macAddress: normalizedMac,
      name: _nameController.text.trim().isEmpty
          ? null
          : _nameController.text.trim(),
      mqttPass: _mqttPassController.text,
    );
  }

  void _generatePassword() {
    const uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const lowercase = 'abcdefghijklmnopqrstuvwxyz';
    const digits = '0123456789';
    const specials = r'!@#$%^&*()_+-=[]{}|;:,.<>?';
    const all = uppercase + lowercase + digits + specials;
    final random = Random.secure();

    final chars = <String>[
      uppercase[random.nextInt(uppercase.length)],
      lowercase[random.nextInt(lowercase.length)],
      digits[random.nextInt(digits.length)],
      specials[random.nextInt(specials.length)],
      for (var i = 0; i < 12; i++) all[random.nextInt(all.length)],
    ]..shuffle(random);

    _mqttPassController.text = chars.join();
    CoreSnackBar.show(
      context,
      message: 'Generated a strong MQTT password.',
      level: SnackBarLevel.info,
    );
  }

  String _normalizeMac(String value) {
    final hex = value.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');
    final clipped = hex.length > 12 ? hex.substring(0, 12) : hex;
    final parts = <String>[];
    for (var i = 0; i < clipped.length; i += 2) {
      final end = min(i + 2, clipped.length);
      parts.add(clipped.substring(i, end));
    }
    return parts.join(':');
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.registration, required this.mqttPass});

  final ManualDeviceRegistration registration;
  final String mqttPass;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final successColor = appColors?.success ?? colorScheme.primary;
    final cliCommands = _buildCliCommands(registration, mqttPass);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.check_circle_outline, size: 92, color: successColor),
          const SizedBox(height: 24),
          Text(
            'Device Created',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Save these credentials now. The device access token is shown once.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 28),
          _InfoTile(
            icon: Icons.label_outline,
            label: 'Name',
            value: registration.name,
          ),
          _InfoTile(
            icon: Icons.memory,
            label: 'MAC Address',
            value: registration.macAddress,
            copyable: true,
          ),
          _InfoTile(
            icon: Icons.toggle_on_outlined,
            label: 'Status',
            value: registration.status.isEmpty ? 'active' : registration.status,
          ),
          const SizedBox(height: 12),
          _CopyBox(
            label: 'Device Access Token',
            value: registration.accessToken,
            warning:
                'Copy this token before leaving this screen. It cannot be retrieved again.',
          ),
          const SizedBox(height: 16),
          _CopyBox(
            label: 'MQTT Password',
            value: mqttPass,
            warning: 'Use the same password when configuring the ESP32.',
          ),
          const SizedBox(height: 16),
          _CliCommandsSection(commands: cliCommands),
          const SizedBox(height: 28),
          ElevatedButton(
            onPressed: () => context.go(AppRoutes.devices),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
            child: const Text('Done & Return to Devices'),
          ),
        ],
      ),
    );
  }

  String _buildCliCommands(
    ManualDeviceRegistration registration,
    String mqttPass,
  ) {
    return 'access-token set ${registration.accessToken}\n'
        'mqtt-password set $mqttPass\n'
        'esp-name set ${registration.name}\n'
        'restart';
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, color: colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (copyable)
            IconButton(
              tooltip: 'Copy $label',
              onPressed: () => _copy(context, value, '$label copied.'),
              icon: const Icon(Icons.copy),
            ),
        ],
      ),
    );
  }
}

class _CopyBox extends StatelessWidget {
  const _CopyBox({
    required this.label,
    required this.value,
    required this.warning,
  });

  final String label;
  final String value;
  final String warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final warningColor = appColors?.warning ?? colorScheme.tertiary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy $label',
                onPressed: () => _copy(context, value, '$label copied.'),
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
          SelectableText(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: warningColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  warning,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CliCommandsSection extends StatelessWidget {
  const _CliCommandsSection({required this.commands});

  final String commands;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ExpansionTile(
        leading: Icon(Icons.terminal, color: colorScheme.primary),
        title: const Text('Serial CLI commands'),
        subtitle: const Text('Advanced setup over USB serial or terminal app'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text(
            'Use these only when configuring the ESP32 manually through its '
            'serial CLI, usually from a computer.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: SelectableText(
              commands,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _copy(context, commands, 'CLI commands copied.'),
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy commands'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _copy(BuildContext context, String value, String message) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  CoreSnackBar.show(context, message: message, level: SnackBarLevel.info);
}
