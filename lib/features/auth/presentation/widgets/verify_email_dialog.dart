import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/features/auth/presentation/pages/otp_screen.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class VerifyEmailDialog extends StatelessWidget {
  const VerifyEmailDialog({super.key, required this.email});

  final String email;

  static void show(BuildContext context, {required String email}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => VerifyEmailDialog(email: email),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      title: Text(
        "Verify Your Email",
        style: theme.textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
      ),
      content: Text(
        "You have to verify your email in order to use all the features.",
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BlocProvider(
                  create: (_) =>
                      serviceLocator<SettingsCubit>()
                        ..beginEmailVerification(email),
                  child: OtpScreen(email: email),
                ),
              ),
            );
          },
          child: const Text("Yes, Verify"),
        ),
      ],
    );
  }
}
