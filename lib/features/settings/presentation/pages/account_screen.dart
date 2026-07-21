import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nexusflow_mobile/core/common/widgets/dashboard_breadcrumb_header.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/settings/presentation/cubit/settings/settings_cubit.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SettingsCubit>().loadCurrentUser();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        const DashboardBreadcrumbHeader(
          parentLabel: 'Settings',
          parentRoute: AppRoutes.settings,
          title: 'Account',
          icon: Icons.settings_outlined,
        ),
        Expanded(
          child: BlocConsumer<SettingsCubit, SettingsState>(
            listener: (context, state) {
              if (state is SettingsFailure) {
                CoreSnackBar.show(
                  context,
                  message: state.message,
                  level: SnackBarLevel.error,
                );
              } else if (state is SettingsGenerateOtpSuccess) {
                context.push(AppRoutes.otp, extra: state.email);
              } else if (state is SettingsResetPasswordOtpSuccess) {
                context.push(AppRoutes.resetPassword, extra: state.email);
              }
            },
            builder: (context, state) {
              final cubit = context.read<SettingsCubit>();
              final isLoading = state is SettingsLoading;
              final isResetLoading = state is SettingsResetPasswordLoading;
              final email = state is SettingsLoaded
                  ? state.email
                  : cubit.email ?? '';
              final username = state is SettingsLoaded
                  ? state.username
                  : cubit.username ?? '';
              final roles = state is SettingsLoaded ? state.roles : cubit.roles;
              final isEmailVerified = state is SettingsLoaded
                  ? state.isEmailVerified
                  : cubit.isEmailVerified;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ProfileCard(
                    username: username,
                    email: email,
                    roles: roles,
                    isEmailVerified: isEmailVerified,
                    isLoading: isLoading,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Account Actions',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _AccountSection(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.verified_outlined,
                          color: isEmailVerified
                              ? colorScheme.onSurfaceVariant
                              : colorScheme.primary,
                        ),
                        title: Text(
                          isEmailVerified ? 'Email Verified' : 'Verify Email',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: isEmailVerified
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          isEmailVerified
                              ? 'Your email is already verified.'
                              : 'Send a code to verify this email.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        trailing: isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              )
                            : Icon(
                                Icons.chevron_right,
                                color: colorScheme.onSurfaceVariant,
                              ),
                        onTap: isLoading || email.isEmpty || isEmailVerified
                            ? null
                            : () => context
                                  .read<SettingsCubit>()
                                  .generateOtpForCurrentUser(),
                      ),
                      Divider(height: 1, color: colorScheme.outlineVariant),
                      ListTile(
                        leading: Icon(
                          Icons.lock_reset,
                          color:
                              theme.extension<AppThemeExtension>()?.warning ??
                              colorScheme.tertiary,
                        ),
                        title: Text(
                          'Reset Password',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          'Send a password reset code to your email.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        trailing: isResetLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              )
                            : Icon(
                                Icons.chevron_right,
                                color: colorScheme.onSurfaceVariant,
                              ),
                        onTap: isResetLoading || email.isEmpty
                            ? null
                            : () => context
                                  .read<SettingsCubit>()
                                  .generateOtpForResetPassword(),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.username,
    required this.email,
    required this.roles,
    required this.isEmailVerified,
    required this.isLoading,
  });

  final String username;
  final String email;
  final List<String> roles;
  final bool isEmailVerified;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final successColor =
        theme.extension<AppThemeExtension>()?.success ?? colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.person_outline, color: colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      username.isEmpty ? 'Account' : username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email.isEmpty ? 'No email available' : email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ProfileBadge(
                label: isEmailVerified ? 'Email verified' : 'Email unverified',
                icon: isEmailVerified
                    ? Icons.verified_outlined
                    : Icons.mark_email_unread_outlined,
                color: isEmailVerified ? successColor : colorScheme.primary,
              ),
              for (final role in roles)
                _ProfileBadge(
                  label: _roleLabel(role),
                  icon: Icons.admin_panel_settings_outlined,
                  color: _roleColor(context, role),
                ),
              if (roles.isEmpty)
                _ProfileBadge(
                  label: 'No roles',
                  icon: Icons.info_outline,
                  color: colorScheme.onSurfaceVariant,
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _roleLabel(String role) {
    if (role.isEmpty) return 'Role';
    return '${role[0].toUpperCase()}${role.substring(1)}';
  }

  Color _roleColor(BuildContext context, String role) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    return switch (role.toLowerCase()) {
      'owner' => warningColor,
      'admin' => colorScheme.primary,
      _ => colorScheme.onSurfaceVariant,
    };
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountSection extends StatelessWidget {
  const _AccountSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
