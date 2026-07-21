import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/common/widgets/dashboard_breadcrumb_header.dart';
import 'package:nexusflow_mobile/core/common/widgets/search_field.dart';
import 'package:nexusflow_mobile/core/constants/constants.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/core/utils/core_snackbar.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_policy_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/module_alert_reading.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_policies/alert_policies_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_policies/alert_policies_state.dart';
import 'package:nexusflow_mobile/init_dependencies.dart';

class AlertPoliciesPage extends StatelessWidget {
  const AlertPoliciesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => serviceLocator<AlertPoliciesCubit>()..load(),
      child: const AlertPoliciesView(),
    );
  }
}

class AlertPoliciesView extends StatefulWidget {
  const AlertPoliciesView({super.key});

  @override
  State<AlertPoliciesView> createState() => _AlertPoliciesViewState();
}

class _AlertPoliciesViewState extends State<AlertPoliciesView> {
  final _searchController = TextEditingController();
  AlertPolicy? _editingPolicy;
  bool _isCreating = false;

  bool get _isFormOpen => _isCreating || _editingPolicy != null;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AlertPoliciesCubit, AlertPoliciesState>(
      listener: (context, state) {
        if (state.actionErrorMessage != null) {
          CoreSnackBar.show(
            context,
            message: state.actionErrorMessage!,
            level: SnackBarLevel.error,
          );
        }
      },
      builder: (context, state) {
        final header = _AlertPoliciesHeader(
          onRefresh: () => context.read<AlertPoliciesCubit>().load(
            moduleId: state.moduleFilter,
          ),
        );

        if (state.status == AlertPoliciesStatus.loading &&
            state.policies.isEmpty) {
          return Column(
            children: [
              header,
              const Expanded(child: Center(child: CircularProgressIndicator())),
            ],
          );
        }

        if (state.status == AlertPoliciesStatus.failure) {
          return Column(
            children: [
              header,
              Expanded(
                child: _FailureBody(
                  message:
                      state.errorMessage ?? 'Failed to load alert policies',
                  onRetry: () => context.read<AlertPoliciesCubit>().load(
                    moduleId: state.moduleFilter,
                  ),
                ),
              ),
            ],
          );
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: _isFormOpen
              ? Column(
                  key: ValueKey(_editingPolicy?.id ?? 'new-policy-shell'),
                  children: [
                    header,
                    Expanded(
                      child: _AlertPolicyForm(
                        key: ValueKey(_editingPolicy?.id ?? 'new-policy'),
                        policy: _editingPolicy,
                        state: state,
                        onCancel: _closeForm,
                        onSubmit: (draft) {
                          final cubit = context.read<AlertPoliciesCubit>();
                          if (_editingPolicy == null) {
                            return cubit.createPolicy(draft);
                          }
                          return cubit.updatePolicy(
                            policyId: _editingPolicy!.id,
                            draft: draft,
                          );
                        },
                      ),
                    ),
                  ],
                )
              : _AlertPolicyList(
                  key: const ValueKey('policy-list'),
                  state: state,
                  searchController: _searchController,
                  onRefresh: () => context.read<AlertPoliciesCubit>().load(
                    moduleId: state.moduleFilter,
                  ),
                  onCreate: () {
                    setState(() {
                      _isCreating = true;
                      _editingPolicy = null;
                    });
                  },
                  onEdit: (policy) {
                    setState(() {
                      _editingPolicy = policy;
                      _isCreating = false;
                    });
                  },
                ),
        );
      },
    );
  }

  void _closeForm() {
    setState(() {
      _isCreating = false;
      _editingPolicy = null;
    });
  }
}

class _AlertPoliciesHeader extends StatelessWidget {
  const _AlertPoliciesHeader({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return DashboardBreadcrumbHeader(
      parentLabel: 'Settings',
      parentRoute: AppRoutes.settings,
      title: 'Alert Policies',
      icon: Icons.settings_outlined,
      trailing: IconButton(
        tooltip: 'Refresh',
        onPressed: onRefresh,
        icon: const Icon(Icons.refresh_rounded),
      ),
    );
  }
}

class _AlertPolicyList extends StatelessWidget {
  const _AlertPolicyList({
    super.key,
    required this.state,
    required this.searchController,
    required this.onRefresh,
    required this.onCreate,
    required this.onEdit,
  });

  final AlertPoliciesState state;
  final TextEditingController searchController;
  final VoidCallback onRefresh;
  final VoidCallback onCreate;
  final ValueChanged<AlertPolicy> onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final policies = state.filteredPolicies;

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _AlertPoliciesHeader(onRefresh: onRefresh),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Global default rules used to seed module alerts.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SearchField(
                      controller: searchController,
                      hintText: 'Search policies...',
                      onChanged: context
                          .read<AlertPoliciesCubit>()
                          .setSearchQuery,
                    ),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _AlertPolicyFilterHeaderDelegate(
                child: _ModuleFilter(state: state),
              ),
            ),
            if (policies.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No policies found',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                sliver: SliverList.builder(
                  itemCount: policies.length,
                  itemBuilder: (context, index) {
                    final policy = policies[index];
                    return _AlertPolicyCard(
                      policy: policy,
                      isDeleting: state.deletingPolicyIds.contains(policy.id),
                      onEdit: () => onEdit(policy),
                    );
                  },
                ),
              ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded),
            label: const Text('New'),
          ),
        ),
      ],
    );
  }
}

class _AlertPolicyFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _AlertPolicyFilterHeaderDelegate({required this.child});

  final Widget child;

  static const double _height = 54;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      elevation: overlapsContent ? 1 : 0,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 7, 16, 9),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(_AlertPolicyFilterHeaderDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}

class _ModuleFilter extends StatelessWidget {
  const _ModuleFilter({required this.state});

  final AlertPoliciesState state;

  @override
  Widget build(BuildContext context) {
    final modules = ModuleAlertCapabilities.supportedModuleIds;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: state.moduleFilter == null,
              onSelected: (_) => context.read<AlertPoliciesCubit>().load(),
            ),
          ),
          for (final moduleId in modules)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(_moduleName(moduleId)),
                selected: state.moduleFilter == moduleId,
                onSelected: (_) =>
                    context.read<AlertPoliciesCubit>().load(moduleId: moduleId),
              ),
            ),
        ],
      ),
    );
  }
}

class _AlertPolicyCard extends StatelessWidget {
  const _AlertPolicyCard({
    required this.policy,
    required this.isDeleting,
    required this.onEdit,
  });

  final AlertPolicy policy;
  final bool isDeleting;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final condition = _conditionText(policy);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: 0,
      color: policy.isActive
          ? colorScheme.surface
          : colorScheme.surface.withValues(alpha: 0.72),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        policy.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_moduleName(policy.moduleId)} / ${policy.readingKey}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isDeleting)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else ...[
                  IconButton(
                    tooltip: 'Edit policy',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete policy',
                    onPressed: () => _confirmDelete(context, policy),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PolicyBadge(
                  label: policy.defaultSeverity.rawValue,
                  icon: _severityIcon(policy.defaultSeverity),
                  color: _severityColor(context, policy.defaultSeverity),
                ),
                _PolicyBadge(
                  label: condition,
                  icon: Icons.tune_rounded,
                  color: colorScheme.primary,
                ),
                if (policy.required)
                  _PolicyBadge(
                    label: 'Required',
                    icon: Icons.lock_outline_rounded,
                    color: warningColor,
                  ),
                if (policy.thresholdRequired)
                  _PolicyBadge(
                    label: 'Threshold required',
                    icon: Icons.rule_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                if (!policy.isActive)
                  _PolicyBadge(
                    label: 'Inactive',
                    icon: Icons.pause_circle_outline_rounded,
                    color: colorScheme.error,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Operators: ${policy.supportedOperators.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AlertPolicy policy) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete policy?'),
        content: Text(
          'This will remove "${policy.label}" from the global policy catalog.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await context.read<AlertPoliciesCubit>().deletePolicy(policy);
  }
}

class _AlertPolicyForm extends StatefulWidget {
  const _AlertPolicyForm({
    super.key,
    required this.policy,
    required this.state,
    required this.onCancel,
    required this.onSubmit,
  });

  final AlertPolicy? policy;
  final AlertPoliciesState state;
  final VoidCallback onCancel;
  final Future<bool> Function(AlertPolicyDraft draft) onSubmit;

  @override
  State<_AlertPolicyForm> createState() => _AlertPolicyFormState();
}

class _AlertPolicyFormState extends State<_AlertPolicyForm> {
  static const _allOperators = [
    '>',
    '<',
    '>=',
    '<=',
    '=',
    'between',
    'outside',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _minController;
  late final TextEditingController _maxController;

  late String _moduleId;
  late String _readingKey;
  late String _defaultOperator;
  late PushNotificationSeverity _defaultSeverity;
  late Set<String> _supportedOperators;
  late bool _required;
  late bool _thresholdRequired;
  late bool _defaultEnabled;
  late bool _isActive;
  String? _localError;

  bool get _isEditing => widget.policy != null;
  bool get _isRange => _isRangeOperator(_defaultOperator);

  @override
  void initState() {
    super.initState();
    final draft = widget.policy == null
        ? emptyAlertPolicyDraft()
        : draftFromPolicy(widget.policy!);
    _moduleId = draft.moduleId;
    _readingKey = draft.readingKey;
    _defaultOperator = draft.defaultOperator;
    _defaultSeverity = draft.defaultSeverity;
    _supportedOperators = draft.supportedOperators.toSet();
    _required = draft.required;
    _thresholdRequired = draft.thresholdRequired;
    _defaultEnabled = draft.defaultEnabled;
    _isActive = draft.isActive;
    _labelController = TextEditingController(text: draft.label);
    _thresholdController = TextEditingController(
      text: _formatNumber(draft.defaultThreshold),
    );
    _minController = TextEditingController(
      text: _formatNumber(draft.defaultMin),
    );
    _maxController = TextEditingController(
      text: _formatNumber(draft.defaultMax),
    );

    if (!_isEditing && _moduleId.isEmpty) {
      final modules = ModuleAlertCapabilities.supportedModuleIds;
      if (modules.isNotEmpty) _setModule(modules.first, seedLabel: true);
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _thresholdController.dispose();
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final readings = ModuleAlertCapabilities.readingsForModule(_moduleId);
    final operators = _supportedOperators.isEmpty
        ? const <String>['>']
        : _supportedOperators.toList(growable: false);

    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (widget.state.actionErrorMessage != null || _localError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _InlineBanner(
                icon: Icons.error_outline_rounded,
                message: _localError ?? widget.state.actionErrorMessage!,
                color: colorScheme.error,
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit policy' : 'Create policy',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: widget.state.isSubmitting
                          ? null
                          : widget.onCancel,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _moduleId.isEmpty ? null : _moduleId,
                  decoration: const InputDecoration(labelText: 'Module'),
                  items: ModuleAlertCapabilities.supportedModuleIds
                      .map(
                        (moduleId) => DropdownMenuItem(
                          value: moduleId,
                          child: Text(_moduleName(moduleId)),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: _isEditing || widget.state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _setModule(value, seedLabel: true));
                        },
                  validator: (value) =>
                      value == null || value.isEmpty ? 'Select a module' : null,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  key: ValueKey('reading-$_moduleId-$_readingKey'),
                  initialValue: _readingKey.isEmpty ? null : _readingKey,
                  decoration: const InputDecoration(labelText: 'Reading key'),
                  items: readings
                      .map(
                        (reading) => DropdownMenuItem(
                          value: reading.readingKey,
                          child: Text(reading.readingKey),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: _isEditing || widget.state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _setReading(value, seedLabel: true));
                        },
                  validator: (value) => value == null || value.isEmpty
                      ? 'Select a reading key'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _labelController,
                  maxLength: 160,
                  decoration: const InputDecoration(labelText: 'Label'),
                  validator: (value) {
                    final label = value?.trim() ?? '';
                    if (label.isEmpty) return 'Label is required';
                    if (label.length > 160) return 'Label is too long';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<PushNotificationSeverity>(
                  initialValue: _defaultSeverity,
                  decoration: const InputDecoration(
                    labelText: 'Default severity',
                  ),
                  items: PushNotificationSeverity.values
                      .map(
                        (severity) => DropdownMenuItem(
                          value: severity,
                          child: Text(severity.rawValue),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _defaultSeverity = value);
                        },
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    'operator-$_defaultOperator-${operators.join()}',
                  ),
                  initialValue: operators.contains(_defaultOperator)
                      ? _defaultOperator
                      : operators.first,
                  decoration: const InputDecoration(
                    labelText: 'Default operator',
                  ),
                  items: operators
                      .map(
                        (operator) => DropdownMenuItem(
                          value: operator,
                          child: Text(operator),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _defaultOperator = value);
                        },
                ),
                const SizedBox(height: 14),
                if (_isRange)
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _minController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Default min',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _maxController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Default max',
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  TextFormField(
                    controller: _thresholdController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Default threshold',
                    ),
                  ),
                const SizedBox(height: 18),
                Text(
                  'Supported operators',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final operator in _allOperators)
                      FilterChip(
                        label: Text(operator),
                        selected: _supportedOperators.contains(operator),
                        onSelected: widget.state.isSubmitting
                            ? null
                            : (_) => _toggleOperator(operator),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                _SwitchCard(
                  title: 'Required',
                  subtitle: 'Reading must produce a rule.',
                  value: _required,
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) => setState(() => _required = value),
                ),
                _SwitchCard(
                  title: 'Threshold required',
                  subtitle: 'Threshold, min, or max must be set.',
                  value: _thresholdRequired,
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) => setState(() => _thresholdRequired = value),
                ),
                _SwitchCard(
                  title: 'Default enabled',
                  subtitle: 'Auto-created rules start enabled.',
                  value: _defaultEnabled,
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) => setState(() => _defaultEnabled = value),
                ),
                _SwitchCard(
                  title: 'Active',
                  subtitle: 'Policy is used when seeding rules.',
                  value: _isActive,
                  onChanged: widget.state.isSubmitting
                      ? null
                      : (value) => setState(() => _isActive = value),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.state.isSubmitting ? null : _submit,
                icon: widget.state.isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isEditing ? 'Save changes' : 'Create policy'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setModule(String moduleId, {required bool seedLabel}) {
    _moduleId = moduleId;
    final readings = ModuleAlertCapabilities.readingsForModule(moduleId);
    _readingKey = readings.isEmpty ? '' : readings.first.readingKey;
    _setReading(_readingKey, seedLabel: seedLabel);
  }

  void _setReading(String readingKey, {required bool seedLabel}) {
    _readingKey = readingKey;
    final reading = ModuleAlertCapabilities.readingFor(
      moduleId: _moduleId,
      readingKey: readingKey,
    );
    final supported = reading?.supportedOperators ?? const ['>'];
    _supportedOperators = supported.toSet();
    _defaultOperator = supported.first;
    if (reading?.valueKind == AlertReadingValueKind.binary) {
      _thresholdController.text = '1';
      _minController.clear();
      _maxController.clear();
    }
    if (seedLabel && reading != null) {
      _labelController.text = reading.label;
    }
  }

  void _toggleOperator(String operator) {
    setState(() {
      if (_supportedOperators.contains(operator)) {
        if (_supportedOperators.length == 1) return;
        _supportedOperators.remove(operator);
      } else {
        _supportedOperators.add(operator);
      }
      if (!_supportedOperators.contains(_defaultOperator)) {
        _defaultOperator = _supportedOperators.first;
      }
    });
  }

  Future<void> _submit() async {
    final draft = _buildDraft();
    if (draft == null) return;

    final success = await widget.onSubmit(draft);
    if (success && mounted) widget.onCancel();
  }

  AlertPolicyDraft? _buildDraft() {
    setState(() => _localError = null);
    if (!_formKey.currentState!.validate()) return null;
    if (_supportedOperators.isEmpty) {
      return _fail('Select at least one supported operator.');
    }
    if (!_supportedOperators.contains(_defaultOperator)) {
      return _fail('Default operator must be supported.');
    }

    num? threshold;
    num? min;
    num? max;
    if (_isRange) {
      min = num.tryParse(_minController.text.trim());
      max = num.tryParse(_maxController.text.trim());
      if (min == null || max == null) {
        return _fail('Default min and max are required.');
      }
      if (min >= max) return _fail('Default min must be less than max.');
    } else {
      threshold = num.tryParse(_thresholdController.text.trim());
      if (threshold == null) {
        return _fail('Default threshold is required.');
      }
    }

    return AlertPolicyDraft(
      moduleId: _moduleId.trim(),
      readingKey: _readingKey.trim(),
      label: _labelController.text.trim(),
      required: _required,
      thresholdRequired: _thresholdRequired,
      defaultEnabled: _defaultEnabled,
      defaultSeverity: _defaultSeverity,
      defaultOperator: _defaultOperator,
      defaultThreshold: threshold,
      defaultMin: min,
      defaultMax: max,
      supportedOperators: _supportedOperators.toList(growable: false),
      isActive: _isActive,
    );
  }

  AlertPolicyDraft? _fail(String message) {
    setState(() => _localError = message);
    return null;
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: SwitchListTile.adaptive(
        value: value,
        onChanged: onChanged,
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }
}

class _PolicyBadge extends StatelessWidget {
  const _PolicyBadge({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineBanner extends StatelessWidget {
  const _InlineBanner({
    required this.icon,
    required this.message,
    required this.color,
  });

  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FailureBody extends StatelessWidget {
  const _FailureBody({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: Theme.of(context).colorScheme.error,
              size: 42,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _moduleName(String moduleId) {
  return switch (moduleId) {
    'MQ2-Sensor' => 'MQ2 Sensor',
    'DHT-Sensor-11' => 'DHT11',
    'DHT-Sensor-22' => 'DHT22',
    'PIR-Sensor' => 'PIR Sensor',
    'Rain-Sensor' => 'Rain Sensor',
    'Soil-Sensor' => 'Soil Sensor',
    'Ultrasonic-Sensor' => 'Ultrasonic',
    'ESP32-gpio-input' => 'Digital Input',
    'ESP32-gpio-input-pullup' => 'Digital Input Pullup',
    'ESP32-gpio-input-analog' => 'Analog Input',
    _ => moduleId,
  };
}

String _conditionText(AlertPolicy policy) {
  if (_isRangeOperator(policy.defaultOperator)) {
    return '${policy.defaultOperator} ${_formatNumber(policy.defaultMin)} - ${_formatNumber(policy.defaultMax)}';
  }
  final threshold = _formatNumber(policy.defaultThreshold);
  return threshold.isEmpty
      ? policy.defaultOperator
      : '${policy.defaultOperator} $threshold';
}

bool _isRangeOperator(String operator) {
  return operator == 'between' || operator == 'outside';
}

String _formatNumber(num? value) {
  if (value == null) return '';
  if (value % 1 == 0) return value.toInt().toString();
  return value.toString();
}

Color _severityColor(BuildContext context, PushNotificationSeverity severity) {
  final theme = Theme.of(context);
  final colorScheme = theme.colorScheme;
  final warningColor =
      theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;

  return switch (severity) {
    PushNotificationSeverity.critical => colorScheme.error,
    PushNotificationSeverity.warning => warningColor,
    PushNotificationSeverity.info => colorScheme.primary,
  };
}

IconData _severityIcon(PushNotificationSeverity severity) {
  return switch (severity) {
    PushNotificationSeverity.critical => Icons.priority_high_rounded,
    PushNotificationSeverity.warning => Icons.warning_amber_rounded,
    PushNotificationSeverity.info => Icons.info_outline_rounded,
  };
}
