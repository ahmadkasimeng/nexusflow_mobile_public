import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/brand_mark.dart';
import 'package:nexusflow_mobile/core/common/widgets/core_text_field.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/core/utils/input_validator.dart';
import 'package:nexusflow_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/auth_button.dart';
import 'package:nexusflow_mobile/features/auth/presentation/widgets/verify_email_dialog.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Create Account"),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        height: double.infinity,
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
        ),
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
              if (state is AuthSuccessNeedsVerification) {
                TextInput.finishAutofillContext(shouldSave: true);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _showVerifyEmailDialog(context);
                });
              }
            },
            builder: (context, state) {
              if (state is AuthLoading) {
                return const Center(child: CircularProgressIndicator());
              }
              return Center(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const BrandMark(text: "Join NexusFlow"),
                        const SizedBox(height: 10),
                        Text(
                          "Start your journey",
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 50),
                        AutofillGroup(
                          onDisposeAction: AutofillContextAction.cancel,
                          child: Column(
                            children: [
                              CoreTextField(
                                labelText: "User Name",
                                controller: _nameController,
                                keyboardType: TextInputType.name,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                // Optional: Add specific name validator if needed
                                validator: (val) {
                                  if (val == null || val.isEmpty) {
                                    return "Name required";
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 24),
                              CoreTextField(
                                labelText: "Email",
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.username,
                                  AutofillHints.email,
                                  AutofillHints.newUsername,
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
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                validator: (val) =>
                                    InputValidator.validatePassword(
                                      val?.trim(),
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: AuthButton(
                            text: "Sign Up",
                            onPressed: () {
                              if (_formKey.currentState!.validate()) {
                                context.read<AuthBloc>().add(
                                  AuthSignUp(
                                    email: _emailController.text.trim(),
                                    password: _passwordController.text.trim(),
                                    name: _nameController.text.trim(),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextButton(
                          onPressed: () {
                            context.go(AppRoutes.login);
                          },
                          child: RichText(
                            text: TextSpan(
                              text: 'Already have an account? ',
                              style: theme.textTheme.bodyMedium,
                              children: [
                                TextSpan(
                                  text: 'Sign In',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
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

  void _showVerifyEmailDialog(BuildContext context) {
    VerifyEmailDialog.show(context, email: _emailController.text.trim());
  }
}
