import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/core_text_field.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/core/utils/input_validator.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/auth_button.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String? email;

  const ResetPasswordScreen({super.key, this.email});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      ResetPasswordRequested(
        email: widget.email ?? '',
        otp: _otpController.text.trim(),
        newPassword: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthPasswordResetSuccess) {
          CoreSnackBar.show(
            context,
            message: 'Password reset successfully!',
            level: SnackBarLevel.info,
          );
          context.go(AppRoutes.login);
        } else if (state is AuthFailure) {
          CoreSnackBar.show(
            context,
            message: state.message,
            level: SnackBarLevel.error,
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Reset Password')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.email != null) ...[
                  Text(
                    'OTP sent to ${widget.email}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                CoreTextField(
                  controller: _otpController,
                  labelText: 'OTP Code',
                  hintText: 'Enter OTP',
                  keyboardType: TextInputType.number,
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'OTP is required' : null,
                ),

                const SizedBox(height: 16),

                CoreTextField(
                  controller: _passwordController,
                  labelText: 'New Password',
                  hintText: 'Min. 6 characters',
                  isObscure: true,
                  validator: (v) => InputValidator.validatePassword(v?.trim()),
                ),

                const SizedBox(height: 16),

                CoreTextField(
                  controller: _confirmController,
                  labelText: 'Confirm Password',
                  hintText: 'Re-enter password',
                  isObscure: true,
                  validator: (v) {
                    if (v != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 32),

                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final isLoading = state is AuthLoading;
                    return SizedBox(
                      width: double.infinity,
                      child: AuthButton(
                        text: 'Reset Password',
                        isLoading: isLoading,
                        onPressed: isLoading ? null : _submit,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
