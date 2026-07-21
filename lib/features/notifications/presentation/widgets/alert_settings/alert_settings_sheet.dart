import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/iot_module_alert_settings_target.dart';
import 'package:nexusflow_mobile/core/notifications/domain/entities/push_notification_severity.dart';
import 'package:nexusflow_mobile/core/theme/new_theme/app_theme_extension.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/alert_rule_draft.dart';
import 'package:nexusflow_mobile/features/notifications/domain/entities/module_alert_reading.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_settings/alert_settings_cubit.dart';
import 'package:nexusflow_mobile/features/notifications/presentation/cubit/alert_settings/alert_settings_state.dart';

class IotModuleAlertSettingsSheet extends StatefulWidget {
  const IotModuleAlertSettingsSheet({required this.target, super.key});

  final IotModuleAlertSettingsTarget target;

  @override
  State<IotModuleAlertSettingsSheet> createState() =>
      _IotModuleAlertSettingsSheetState();
}

class _IotModuleAlertSettingsSheetState
    extends State<IotModuleAlertSettingsSheet> {
  AlertRule? _editingRule;
  bool _isCreating = false;

  bool get _isFormOpen => _isCreating || _editingRule != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final height = MediaQuery.sizeOf(context).height * 0.88;

    return SafeArea(
      top: false,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.35,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: colorScheme.primary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notification settings',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.target.moduleName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (!widget.target.flowNotificationsEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _InlineBanner(
                  icon: Icons.info_outline_rounded,
                  message:
                      'Flow notifications are off. These rules will take effect after enabling notifications for this flow.',
                  color: colorScheme.primary,
                ),
              ),
            Expanded(
              child: BlocBuilder<AlertSettingsCubit, AlertSettingsState>(
                builder: (context, state) {
                  if (state.status == AlertSettingsStatus.loading ||
                      state.status == AlertSettingsStatus.initial) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state.status == AlertSettingsStatus.failure) {
                    return _FailureBody(
                      message:
                          state.errorMessage ?? 'Failed to load alert rules',
                      onRetry: () => context.read<AlertSettingsCubit>().load(
                        widget.target,
                      ),
                    );
                  }

                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: _isFormOpen
                        ? _AlertRuleForm(
                            key: ValueKey(_editingRule?.id ?? 'new-alert-rule'),
                            state: state,
                            rule: _editingRule,
                            onCancel: _closeForm,
                            onSubmit: (draft) {
                              final cubit = context.read<AlertSettingsCubit>();
                              if (_editingRule == null) {
                                return cubit.createRule(draft);
                              }
                              return cubit.updateRule(
                                ruleId: _editingRule!.id,
                                draft: draft,
                              );
                            },
                          )
                        : _AlertRuleList(
                            key: const ValueKey('alert-rule-list'),
                            state: state,
                            onAdd: () => _openCreate(state),
                            onEdit: (rule) {
                              setState(() {
                                _editingRule = rule;
                                _isCreating = false;
                              });
                            },
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCreate(AlertSettingsState state) {
    final available = state.supportedReadings
        .where((reading) => !state.usedReadingKeys.contains(reading.readingKey))
        .toList(growable: false);

    if (available.isEmpty) {
      context.read<AlertSettingsCubit>().emitActionError(
        'All supported readings already have alert rules.',
      );
      return;
    }

    setState(() {
      _isCreating = true;
      _editingRule = null;
    });
  }

  void _closeForm() {
    setState(() {
      _isCreating = false;
      _editingRule = null;
    });
  }
}

class _AlertRuleList extends StatelessWidget {
  const _AlertRuleList({
    super.key,
    required this.state,
    required this.onAdd,
    required this.onEdit,
  });

  final AlertSettingsState state;
  final VoidCallback onAdd;
  final ValueChanged<AlertRule> onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canAdd = state.supportedReadings.any(
      (reading) => !state.usedReadingKeys.contains(reading.readingKey),
    );

    return Column(
      children: [
        if (state.actionErrorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _InlineBanner(
              icon: Icons.error_outline_rounded,
              message: state.actionErrorMessage!,
              color: theme.colorScheme.error,
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              if (state.rules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text(
                      'No alert rules configured',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                for (final rule in state.rules)
                  _AlertRuleCard(
                    rule: rule,
                    readingLabel: _labelForReading(state, rule.readingKey),
                    isRequired: state.isRequired(rule.readingKey),
                    isUpdating: state.updatingRuleIds.contains(rule.id),
                    isDeleting: state.deletingRuleIds.contains(rule.id),
                    onEdit: () => onEdit(rule),
                  ),
              if (!canAdd)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'All supported readings already have rules.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canAdd ? onAdd : null,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add rule'),
            ),
          ),
        ),
      ],
    );
  }
}

class _AlertRuleCard extends StatelessWidget {
  const _AlertRuleCard({
    required this.rule,
    required this.readingLabel,
    required this.isRequired,
    required this.isUpdating,
    required this.isDeleting,
    required this.onEdit,
  });

  final AlertRule rule;
  final String readingLabel;
  final bool isRequired;
  final bool isUpdating;
  final bool isDeleting;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final busy = isUpdating || isDeleting;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: 0,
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
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              readingLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (isRequired) ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message:
                                  'Required rules cannot be disabled or deleted.',
                              child: Icon(
                                Icons.lock_outline_rounded,
                                size: 15,
                                color: warningColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _conditionText(rule),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Switch.adaptive(
                    value: rule.enabled,
                    onChanged: isRequired
                        ? null
                        : (value) => context
                              .read<AlertSettingsCubit>()
                              .setRuleEnabled(rule, value),
                    activeThumbColor: colorScheme.primary,
                    activeTrackColor: colorScheme.primary.withValues(
                      alpha: 0.4,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatusBadge(
                  label: rule.enabled ? 'Enabled' : 'Disabled',
                  icon: rule.enabled
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  color: rule.enabled
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                _StatusBadge(
                  label: rule.severity.rawValue,
                  icon: _severityIcon(rule.severity),
                  color: _severityColor(context, rule.severity),
                ),
                if (isRequired)
                  _StatusBadge(
                    label: 'Required',
                    icon: Icons.lock_outline_rounded,
                    color: warningColor,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              rule.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              rule.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: busy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: isRequired
                      ? 'Required rules cannot be deleted'
                      : 'Delete rule',
                  onPressed: busy || isRequired
                      ? null
                      : () => _confirmDelete(context, rule),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AlertRule rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete rule?'),
        content: const Text('This alert rule will be removed from the module.'),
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
    await context.read<AlertSettingsCubit>().deleteRule(rule);
  }
}

class _AlertRuleForm extends StatefulWidget {
  const _AlertRuleForm({
    super.key,
    required this.state,
    required this.rule,
    required this.onCancel,
    required this.onSubmit,
  });

  final AlertSettingsState state;
  final AlertRule? rule;
  final VoidCallback onCancel;
  final Future<bool> Function(AlertRuleDraft draft) onSubmit;

  @override
  State<_AlertRuleForm> createState() => _AlertRuleFormState();
}

class _AlertRuleFormState extends State<_AlertRuleForm> {
  static const int _titleLimit = 60;
  static const int _bodyLimit = 160;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _thresholdController;
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;

  String? _readingKey;
  String _operator = '>';
  PushNotificationSeverity _severity = PushNotificationSeverity.warning;
  bool _enabled = true;
  String? _localError;

  bool get _isEditing => widget.rule != null;
  bool get _isRange => _isRangeOperator(_operator);

  @override
  void initState() {
    super.initState();
    _thresholdController = TextEditingController();
    _minController = TextEditingController();
    _maxController = TextEditingController();
    _titleController = TextEditingController();
    _bodyController = TextEditingController();

    final rule = widget.rule;
    if (rule != null) {
      _readingKey = rule.readingKey;
      _operator = rule.operator;
      _severity = rule.severity;
      _enabled = rule.enabled;
      _thresholdController.text = _formatNumber(rule.threshold);
      _minController.text = _formatNumber(rule.min);
      _maxController.text = _formatNumber(rule.max);
      _titleController.text = rule.title;
      _bodyController.text = rule.body;
    } else {
      final reading = _firstAvailableReading();
      _readingKey = reading?.readingKey;
      if (_readingKey != null) _applyDefaultsForReading(_readingKey!);
    }
  }

  @override
  void dispose() {
    _thresholdController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final warningColor =
        theme.extension<AppThemeExtension>()?.warning ?? colorScheme.tertiary;
    final state = widget.state;
    final readingKey = _readingKey;
    final policy = readingKey == null ? null : state.policyFor(readingKey);
    final isRequired = readingKey != null && state.isRequired(readingKey);
    final operators = readingKey == null
        ? const <String>['>']
        : _operatorsFor(state, readingKey);
    final availableReadings = _availableReadingsForForm();

    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (state.actionErrorMessage != null || _localError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: _InlineBanner(
                icon: Icons.error_outline_rounded,
                message: _localError ?? state.actionErrorMessage!,
                color: theme.colorScheme.error,
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isEditing ? 'Edit rule' : 'Add rule',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: state.isSubmitting ? null : widget.onCancel,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_isEditing)
                  _ReadOnlyField(
                    label: 'Reading',
                    value: _labelForReading(state, readingKey ?? ''),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey('reading-$readingKey'),
                    initialValue: readingKey,
                    decoration: const InputDecoration(labelText: 'Reading'),
                    items: availableReadings
                        .map(
                          (reading) => DropdownMenuItem(
                            value: reading.readingKey,
                            child: Text(reading.label),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: state.isSubmitting
                        ? null
                        : (value) {
                            if (value == null) return;
                            setState(() {
                              _readingKey = value;
                              _localError = null;
                              _applyDefaultsForReading(value);
                            });
                          },
                  ),
                if (isRequired) ...[
                  const SizedBox(height: 10),
                  _InlineBanner(
                    icon: Icons.lock_outline_rounded,
                    message:
                        'This reading is required. It cannot be disabled or deleted.',
                    color: warningColor,
                  ),
                ],
                if (policy == null && readingKey != null) ...[
                  const SizedBox(height: 10),
                  _InlineBanner(
                    icon: Icons.tune_rounded,
                    message:
                        'No policy was found for this reading, so defaults are only a starting point.',
                    color: colorScheme.primary,
                  ),
                ],
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  key: ValueKey('operator-$readingKey-$_operator'),
                  initialValue: operators.contains(_operator)
                      ? _operator
                      : operators.first,
                  decoration: const InputDecoration(labelText: 'Operator'),
                  items: operators
                      .map(
                        (operator) => DropdownMenuItem(
                          value: operator,
                          child: Text(operator),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() {
                            _operator = value;
                            _localError = null;
                            if (_isRange) {
                              _thresholdController.clear();
                            } else {
                              _minController.clear();
                              _maxController.clear();
                            }
                          });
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
                          decoration: const InputDecoration(labelText: 'Min'),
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
                          decoration: const InputDecoration(labelText: 'Max'),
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
                    decoration: const InputDecoration(labelText: 'Threshold'),
                  ),
                const SizedBox(height: 14),
                DropdownButtonFormField<PushNotificationSeverity>(
                  key: ValueKey('severity-${_severity.rawValue}'),
                  initialValue: _severity,
                  decoration: const InputDecoration(labelText: 'Severity'),
                  items: PushNotificationSeverity.values
                      .map(
                        (severity) => DropdownMenuItem(
                          value: severity,
                          child: Text(severity.rawValue),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: state.isSubmitting
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() => _severity = value);
                        },
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: isRequired ? true : _enabled,
                  onChanged: state.isSubmitting || isRequired
                      ? null
                      : (value) => setState(() => _enabled = value),
                  title: const Text('Enabled'),
                  subtitle: Text(
                    isRequired
                        ? 'Required rules stay enabled.'
                        : 'Disabled rules are saved but will not fire.',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  maxLength: _titleLimit,
                  decoration: const InputDecoration(labelText: 'Push title'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _bodyController,
                  maxLength: _bodyLimit,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Push message'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: state.isSubmitting ? null : _submit,
                icon: state.isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isEditing ? 'Save changes' : 'Create rule'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ModuleAlertReading? _firstAvailableReading() {
    final available = _availableReadingsForForm();
    return available.isEmpty ? null : available.first;
  }

  List<ModuleAlertReading> _availableReadingsForForm() {
    if (_isEditing) {
      final reading = widget.state.readingFor(widget.rule!.readingKey);
      return reading == null ? const [] : [reading];
    }
    return widget.state.supportedReadings
        .where(
          (reading) =>
              !widget.state.usedReadingKeys.contains(reading.readingKey),
        )
        .toList(growable: false);
  }

  void _applyDefaultsForReading(String readingKey) {
    final state = widget.state;
    final policy = state.policyFor(readingKey);
    final reading = state.readingFor(readingKey);
    final operators = _operatorsFor(state, readingKey);
    final operator = policy?.defaultOperator;
    _operator = operator != null && operators.contains(operator)
        ? operator
        : operators.first;
    _severity = policy?.defaultSeverity ?? PushNotificationSeverity.warning;
    _enabled = policy?.required == true || (policy?.defaultEnabled ?? true);

    if (_isRangeOperator(_operator)) {
      _thresholdController.clear();
      _minController.text = _formatNumber(policy?.defaultMin);
      _maxController.text = _formatNumber(policy?.defaultMax);
    } else {
      _minController.clear();
      _maxController.clear();
      final fallbackThreshold =
          reading?.valueKind == AlertReadingValueKind.binary ? 1 : null;
      _thresholdController.text = _formatNumber(
        policy?.defaultThreshold ?? fallbackThreshold,
      );
    }

    final label = policy?.label ?? reading?.label ?? readingKey;
    _titleController.text = _limited('$label Alert', _titleLimit);
    _bodyController.text = _limited(
      '$label condition met for ${state.target?.moduleName ?? 'this module'}.',
      _bodyLimit,
    );
  }

  List<String> _operatorsFor(AlertSettingsState state, String readingKey) {
    final policyOperators = state.policyFor(readingKey)?.supportedOperators;
    if (policyOperators != null && policyOperators.isNotEmpty) {
      return policyOperators;
    }
    return state.readingFor(readingKey)?.supportedOperators ?? const ['>'];
  }

  Future<void> _submit() async {
    final draft = _buildDraft();
    if (draft == null) return;

    final success = await widget.onSubmit(draft);
    if (success && mounted) {
      widget.onCancel();
    }
  }

  AlertRuleDraft? _buildDraft() {
    final readingKey = _readingKey;
    final target = widget.state.target;
    if (readingKey == null || target == null || target.nodeId == null) {
      return _fail('This module is missing rule context.');
    }

    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (title.isEmpty) return _fail('Push title is required.');
    if (body.isEmpty) return _fail('Push message is required.');
    if (title.length > _titleLimit) {
      return _fail('Push title must be $_titleLimit characters or fewer.');
    }
    if (body.length > _bodyLimit) {
      return _fail('Push message must be $_bodyLimit characters or fewer.');
    }

    num? threshold;
    num? min;
    num? max;
    if (_isRange) {
      min = num.tryParse(_minController.text.trim());
      max = num.tryParse(_maxController.text.trim());
      if (min == null || max == null) {
        return _fail('Min and max are required for range operators.');
      }
      if (min >= max) return _fail('Min must be less than max.');
    } else {
      threshold = num.tryParse(_thresholdController.text.trim());
      if (threshold == null) return _fail('Threshold is required.');
    }

    return AlertRuleDraft(
      nodeId: target.nodeId!.trim(),
      moduleId: target.moduleId,
      readingKey: readingKey,
      operator: _operator,
      threshold: threshold,
      min: min,
      max: max,
      severity: _severity,
      enabled: widget.state.isRequired(readingKey) ? true : _enabled,
      title: title,
      body: body,
    );
  }

  AlertRuleDraft? _fail(String message) {
    setState(() => _localError = message);
    return null;
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: Text(value, style: theme.textTheme.bodyLarge),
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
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

String _labelForReading(AlertSettingsState state, String readingKey) {
  return state.policyFor(readingKey)?.label ??
      state.readingFor(readingKey)?.label ??
      readingKey;
}

String _conditionText(AlertRule rule) {
  if (_isRangeOperator(rule.operator)) {
    return '${rule.operator} ${_formatNumber(rule.min)} - ${_formatNumber(rule.max)}';
  }
  return '${rule.operator} ${_formatNumber(rule.threshold)}';
}

bool _isRangeOperator(String operator) {
  return operator == 'between' || operator == 'outside';
}

String _formatNumber(num? value) {
  if (value == null) return '';
  if (value % 1 == 0) return value.toInt().toString();
  return value.toString();
}

String _limited(String value, int limit) {
  if (value.length <= limit) return value;
  return value.substring(0, limit);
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
