import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_text_style_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  const OtpScreen({super.key, required this.email});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _controllers.map((c) => c.text).join();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SettingsCubit, SettingsState>(
      listener: (context, state) {
        if (state is SettingsVerifyOtpSuccess) {
          CoreSnackBar.show(
            context,
            message: "Email verified successfully! ✅",
            level: SnackBarLevel.info,
          );
          context.go(AppRoutes.home);
        }
        if (state is SettingsFailure) {
          CoreSnackBar.show(
            context,
            message: state.message,
            level: SnackBarLevel.error,
          );
        }
      },
      builder: (context, state) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final appText = theme.extension<AppTextStyleExtension>();

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: const Text("Verify Email"),
          ),
          body: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.email_outlined,
                  color: colorScheme.onSurface,
                  size: 64,
                ),
                const SizedBox(height: 24),
                Text(
                  "Enter the 6-digit code",
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Sent to ${widget.email}",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 40),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(6, (index) {
                    return SizedBox(
                      width: 48,
                      child: TextField(
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        textAlign: TextAlign.center,
                        maxLength: 1,
                        keyboardType: TextInputType.number,
                        style:
                            (appText?.controlValue ??
                                    theme.textTheme.titleLarge)
                                ?.copyWith(color: colorScheme.onSurface),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: colorScheme.surfaceContainerHigh,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        onChanged: (val) {
                          if (val.isNotEmpty && index < 5) {
                            _focusNodes[index + 1].requestFocus();
                          } else if (val.isEmpty && index > 0) {
                            _focusNodes[index - 1].requestFocus();
                          }
                        },
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: state is SettingsLoading
                        ? null
                        : () {
                            if (_otpCode.length == 6) {
                              context.read<SettingsCubit>().verifyOtp(
                                otp: _otpCode,
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: state is SettingsLoading
                        ? CircularProgressIndicator(
                            color: colorScheme.onPrimary,
                          )
                        : const Text("Verify"),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
