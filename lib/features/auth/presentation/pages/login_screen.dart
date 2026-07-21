import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_loading_indicator.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_mark.dart';
import 'package:nexusflow_mobile/core/common/widgets/core_text_field.dart';
import 'package:nexusflow_mobile/core/config/app_environment.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/mqtt/mqtt_connection_manager.dart';
import 'package:nexusflow_mobile/core/network/mqtt_connectivity_monitor.dart';
import 'package:nexusflow_mobile/core/notifications/domain/services/notification_session_lifecycle.dart';
import 'package:nexusflow_mobile/core/mqtt/bloc/mqtt_connection_bloc.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/core/utils/input_validator.dart';
import 'package:nexusflow_mobile/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/auth_button.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/auth_background.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/verify_email_dialog.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _ipController = TextEditingController();
  final _portController = TextEditingController();

  bool _isServerConfigVisible = false;
  bool _isLocalMode = false;

  @override
  void initState() {
    super.initState();
    _loadServerSettings();
  }

  Future<void> _loadServerSettings() async {
    final storage = serviceLocator<FlutterSecureStorage>();
    final isLocalMode =
        AppEnvironment.allowInsecureLocalMode &&
        await storage.read(key: ServerConfigStorageKeys.localMode) == 'true';
    final savedUrl = await storage.read(
      key: ServerConfigStorageKeys.customBaseUrl,
    );
    if (savedUrl != null) {
      try {
        final uri = Uri.parse(savedUrl);
        if (!mounted) return;
        setState(() {
          _isLocalMode = isLocalMode;
          _ipController.text = uri.host;
          _portController.text = uri.port.toString();
        });
      } catch (_) {
        AppLogger.w('Ignoring invalid saved server configuration');
        if (mounted) {
          setState(() {
            _isLocalMode = isLocalMode;
          });
        }
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLocalMode = isLocalMode;
      });
    }
  }

  Future<void> _updateServerConfiguration() async {
    final customBaseUrl =
        "http://${_ipController.text.trim()}:${_portController.text.trim()}";
    final newBaseUrl = AppEnvironment.resolveApiBaseUrl(
      useLocalServer: _isLocalMode,
      customBaseUrl: customBaseUrl,
    );
    final mqttHost = _extractHost(newBaseUrl);
    final probeEndpoint = _extractProbeEndpoint(newBaseUrl);
    final storage = serviceLocator<FlutterSecureStorage>();

    // Re-scope credentials before any HTTP or MQTT client starts using the new
    // origin. A changed origin invalidates both the access token and cookies.
    final bindingResult = await serviceLocator<AuthLocalDataSource>()
        .bindSessionToOrigin(newBaseUrl);
    if (bindingResult == SessionOriginBindingResult.superseded) {
      throw StateError('Server configuration update was superseded.');
    }
    if (bindingResult != SessionOriginBindingResult.unchanged) {
      await serviceLocator<NotificationSessionLifecycle>().clearSessionData();
    }

    // Update Dio
    serviceLocator<Dio>().options.baseUrl = newBaseUrl;
    serviceLocator<MqttConnectionBloc>().add(MqttDisconnectRequested());
    serviceLocator<MqttConnectionManager>().updateBroker(
      host: mqttHost,
      isSecureConnection: !_isLocalMode,
    );
    serviceLocator<MqttConnectivityMonitor>().updateProbeEndpoint(
      host: probeEndpoint.host,
      port: probeEndpoint.port,
    );

    // Persist
    await storage.write(
      key: ServerConfigStorageKeys.localMode,
      value: _isLocalMode ? 'true' : 'false',
    );
    if (_isLocalMode) {
      await storage.write(
        key: ServerConfigStorageKeys.customBaseUrl,
        value: newBaseUrl,
      );
    }
    AppLogger.i('Server transport configuration updated');
  }

  String _extractHost(String baseUrl) {
    return Uri.parse(baseUrl).host;
  }

  ({String host, int port}) _extractProbeEndpoint(String baseUrl) {
    final uri = Uri.parse(baseUrl);
    final defaultPort = uri.scheme == 'https' ? 443 : 80;
    return (host: uri.host, port: uri.hasPort ? uri.port : defaultPort);
  }

  String _selectedServerDescription() {
    if (_isLocalMode) {
      final ip = _ipController.text.trim().isEmpty
          ? 'local server'
          : _ipController.text.trim();
      final port = _portController.text.trim();
      final address = port.isEmpty ? ip : '$ip:$port';
      return 'Attempting to connect to local server ($address)';
    }
    return 'Connecting...';
  }

  void _onAbortLoginPressed() {
    context.read<AuthBloc>().add(AuthLoginAbortRequested());
  }

  Future<void> _onLoginPressed() async {
    if (_formKey.currentState!.validate()) {
      try {
        // Handle Server Config first
        if (_isLocalMode) {
          final ipError = InputValidator.validateIpAddress(
            _ipController.text.trim(),
          );
          final portError = InputValidator.validatePort(
            _portController.text.trim(),
          );

          if (ipError != null) {
            CoreSnackBar.show(
              context,
              message: ipError,
              level: SnackBarLevel.warning,
            );
            return;
          }
          if (portError != null) {
            CoreSnackBar.show(
              context,
              message: portError,
              level: SnackBarLevel.warning,
            );
            return;
          }
        }

        await _updateServerConfiguration();

        if (!mounted) return;
        context.read<AuthBloc>().add(
          AuthLogin(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          ),
        );
      } catch (e) {
        CoreSnackBar.show(
          context,
          message: "Error updating server settings",
          level: SnackBarLevel.error,
        );
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: AuthBackground(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: BlocConsumer<AuthBloc, AuthState>(
            listener: (context, state) {
              if (state is AuthFailure) {
                CoreSnackBar.show(
                  context,
                  message: state.message,
                  level: SnackBarLevel.error,
                );
              }
              if (state is AuthSuccess) {
                TextInput.finishAutofillContext(shouldSave: true);
                CoreSnackBar.show(
                  context,
                  message: "Login Successful! Welcome back ${state.user.name}",
                  level: SnackBarLevel.info,
                );
                context.go(AppRoutes.home);
              }
              if (state is AuthEmailNotVerified) {
                VerifyEmailDialog.show(context, email: state.email);
              }
            },
            builder: (context, state) {
              if (state is AuthLoading) {
                return Center(
                  child: BrandLoadingIndicator(
                    statusMessage: _selectedServerDescription(),
                    action: TextButton(
                      onPressed: _onAbortLoginPressed,
                      child: const Text('Abort'),
                    ),
                  ),
                );
              }
              return Center(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const BrandMark(),
                        Text(
                          "Modular IoT Platform",
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.9,
                            ),
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                        const SizedBox(height: 50),
                        AutofillGroup(
                          onDisposeAction: AutofillContextAction.cancel,
                          child: Column(
                            children: [
                              CoreTextField(
                                labelText: "Email",
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.username,
                                  AutofillHints.email,
                                ],
                                validator: (val) =>
                                    InputValidator.validateEmail(val?.trim()),
                              ),
                              const SizedBox(height: 24),
                              CoreTextField(
                                labelText: "Password",
                                isObscure: true,
                                controller: _passwordController,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                validator: (val) {
                                  if (val == null || val.isEmpty) {
                                    return "Password required";
                                  }
                                  return null;
                                },
                                // Note: Strict password validation usually on Register,
                                // but we can ensure not empty here.
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: AuthButton(
                            text: "Login",
                            onPressed: _onLoginPressed,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Server Configuration Toggle
                        if (AppEnvironment.allowInsecureLocalMode)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _isServerConfigVisible =
                                    !_isServerConfigVisible;
                              });
                            },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isServerConfigVisible
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                Text(
                                  " Configure Development Server",
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (AppEnvironment.allowInsecureLocalMode &&
                            _isServerConfigVisible) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: CoreTextField(
                                    labelText: "IP Address",
                                    hintText: "192.168.1.15",
                                    controller: _ipController,
                                    keyboardType: TextInputType.number,
                                    enabled: _isLocalMode,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 1,
                                  child: CoreTextField(
                                    labelText: "Port",
                                    hintText: "3000",
                                    controller: _portController,
                                    keyboardType: TextInputType.number,
                                    enabled: _isLocalMode,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CheckboxListTile(
                            value: _isLocalMode,
                            onChanged: (value) {
                              setState(() {
                                _isLocalMode = value ?? false;
                              });
                            },
                            title: Text(
                              'Insecure local development mode',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                        const SizedBox(height: 24),

                        TextButton(
                          onPressed: () => context.push('/forgot-password'),
                          child: const Text('Forgot Password?'),
                        ),

                        const SizedBox(height: 24),
                        Text(
                          "Don't have an account?",
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: AuthButton(
                            text: "Register",
                            onPressed: () {
                              context.go(AppRoutes.register);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
