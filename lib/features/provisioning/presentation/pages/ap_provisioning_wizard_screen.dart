import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/dashboard_breadcrumb_header.dart';
import 'package:nexusflow_mobile/core/common/widgets/core_text_field.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/provisioning/presentation/bloc/ap_provisioning_cubit.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class ApProvisioningWizardScreen extends StatelessWidget {
  const ApProvisioningWizardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => serviceLocator<ApProvisioningCubit>(),
      child: const ApProvisioningWizardView(),
    );
  }
}

class ApProvisioningWizardView extends StatefulWidget {
  const ApProvisioningWizardView({super.key});

  @override
  State<ApProvisioningWizardView> createState() =>
      _ApProvisioningWizardViewState();
}

class _ApProvisioningWizardViewState extends State<ApProvisioningWizardView> {
  static const String _defaultMqttPort = '8883';

  final TextEditingController _deviceApPasswordController =
      TextEditingController();
  final TextEditingController _ssidController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _espNameController = TextEditingController();
  final TextEditingController _backendUrlController = TextEditingController();
  final TextEditingController _mqttServerController = TextEditingController();
  final TextEditingController _mqttPortController = TextEditingController(
    text: _defaultMqttPort,
  );
  final GlobalKey<FormState> _apConnectionFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _mqttUseTls = true;

  @override
  void dispose() {
    _deviceApPasswordController.dispose();
    _ssidController.dispose();
    _passwordController.dispose();
    _espNameController.dispose();
    _backendUrlController.dispose();
    _mqttServerController.dispose();
    _mqttPortController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final apiBaseUri = Uri.parse(AppEnvironment.apiBaseUrl);
    _backendUrlController.text = AppEnvironment.apiBaseUrl;
    _mqttServerController.text = apiBaseUri.host;
    // Check connection on start
    context.read<ApProvisioningCubit>().checkWifiConnection();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        const DashboardBreadcrumbHeader(
          parentLabel: 'Devices',
          parentRoute: AppRoutes.devices,
          title: 'New Device Setup',
          icon: Icons.memory_outlined,
        ),
        Expanded(
          child: BlocConsumer<ApProvisioningCubit, ApProvisioningState>(
            listener: (context, state) {
              if (state is ApProvisioningFailure) {
                CoreSnackBar.show(
                  context,
                  message: state.error,
                  level: SnackBarLevel.error,
                );
              } else if (state is ApProvisioningSuccess) {
                // No auto-pop anymore
                CoreSnackBar.show(
                  context,
                  message: "Device Provisioned Successfully!",
                  level: SnackBarLevel.info,
                );
              }
            },
            builder: (context, state) {
              if (state is ApProvisioningLoading) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 24),
                      Text(
                        "Working...",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {
                          context.read<ApProvisioningCubit>().cancelOperation();
                        },
                        child: const Text("Cancel"),
                      ),
                    ],
                  ),
                );
              }

              if (state is ApProvisioningSuccess) {
                return _buildSuccessStep(context);
              }

              if (state is ApProvisioningWifiDisconnected) {
                return _buildConnectStep(context, state.currentSsid);
              }

              if (state is ApProvisioningWifiConnected) {
                return _buildProvisionStep(context);
              }

              // Initial or Error state retry
              return _buildConnectStep(context, "Scanning...");
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessStep(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final successColor = appColors?.success ?? colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, size: 100, color: successColor),
          const SizedBox(height: 24),
          Text(
            "Success!",
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "Credentials have been sent to the device.\nIt should now restart and connect to your home network.",
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => context.go(AppRoutes.devices),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
            child: const Text("Done & Return to Devices"),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectStep(BuildContext context, String? currentSsid) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final warningColor = appColors?.warning ?? colorScheme.tertiary;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: SingleChildScrollView(
        child: Form(
          key: _apConnectionFormKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off, size: 80, color: warningColor),
              const SizedBox(height: 24),
              Text(
                "Connect to Device",
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Please connect your phone to the device Wi-Fi network:\n\n${ApProvisioningCubit.targetSSID}",
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Keep internet available first (mobile data or regular Wi-Fi). "
                "The app fetches a short-lived registration code before provisioning.",
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              if (currentSsid != null)
                Text(
                  "Current Network: $currentSsid",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 32),
              CoreTextField(
                labelText: 'Device Wi-Fi Password',
                hintText: 'Printed on the device or setup card',
                controller: _deviceApPasswordController,
                isObscure: true,
                validator: (value) =>
                    ApProvisioningCubit.validateAccessPointPassword(
                      value ?? '',
                    ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  if (_apConnectionFormKey.currentState!.validate()) {
                    context.read<ApProvisioningCubit>().connectToDeviceAp(
                      accessPointPassword: _deviceApPasswordController.text,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text("Auto-Connect to Device"),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  context.read<ApProvisioningCubit>().checkWifiConnection();
                },
                child: const Text("Manual Check (If already connected)"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProvisionStep(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = theme.extension<AppThemeExtension>();
    final successColor = appColors?.success ?? colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Icon(Icons.wifi_tethering, size: 80, color: successColor),
            const SizedBox(height: 24),
            Text(
              "Configure Wi-Fi",
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "Connected to ESP32_Setup.\nEnter your home Wi-Fi credentials and a friendly ESP name.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            CoreTextField(
              labelText: 'Home Wi-Fi Name (SSID)',
              controller: _ssidController,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter Wi-Fi name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'Wi-Fi Password',
              controller: _passwordController,
              isObscure: true,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter password';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            Divider(color: colorScheme.outlineVariant),
            const SizedBox(height: 16),
            Text(
              "Device Details",
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'ESP Name (Friendly)',
              controller: _espNameController,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter an ESP name';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            Divider(color: colorScheme.outlineVariant),
            const SizedBox(height: 16),
            Text(
              "Device Connectivity",
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "These addresses are saved by the ESP32 and used after it joins your Wi-Fi.",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'Backend URL',
              controller: _backendUrlController,
              keyboardType: TextInputType.url,
              validator: (value) {
                try {
                  AppEnvironment.validateProvisionedDeviceBackendUrl(
                    value ?? '',
                  );
                } on FormatException catch (error) {
                  return error.message;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'MQTT Server',
              controller: _mqttServerController,
              keyboardType: TextInputType.url,
              validator: (value) {
                final server = value?.trim() ?? '';
                if (server.isEmpty) return 'Please enter the MQTT server';
                if (server.contains('://')) {
                  return 'Enter only the MQTT hostname or IP address';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CoreTextField(
              labelText: 'MQTT Port',
              controller: _mqttPortController,
              keyboardType: TextInputType.number,
              validator: (value) {
                final port = int.tryParse(value?.trim() ?? '');
                if (port == null || port < 1 || port > 65535) {
                  return 'Enter a port between 1 and 65535';
                }
                return null;
              },
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use MQTT TLS'),
              subtitle: Text(
                _mqttUseTls
                    ? 'Secure MQTT connection'
                    : 'Plain MQTT connection for the local demo',
              ),
              value: _mqttUseTls,
              onChanged: AppEnvironment.allowInsecureLocalMode
                  ? (value) => setState(() => _mqttUseTls = value)
                  : null,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  context.read<ApProvisioningCubit>().submitCredentials(
                    ssid: _ssidController.text,
                    password: _passwordController.text,
                    espName: _espNameController.text,
                    backendUrl: _backendUrlController.text.trim(),
                    mqttServer: _mqttServerController.text.trim(),
                    mqttPort: int.parse(_mqttPortController.text.trim()),
                    mqttUseTls: _mqttUseTls,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
              child: const Text("Connect Device"),
            ),
          ],
        ),
      ),
    );
  }
}
