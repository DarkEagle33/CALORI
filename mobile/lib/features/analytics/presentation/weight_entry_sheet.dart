import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/analytics_controller.dart';
import '../domain/analytics_models.dart';
import '../domain/weight_trend_calculator.dart';

/// Modal bottom sheet for logging new body weight measurements (kg),
/// editing existing measurements, and deleting measurements from history.
class WeightEntrySheet extends ConsumerStatefulWidget {
  const WeightEntrySheet({
    super.key,
    this.initialEditMeasurement,
  });

  final WeightMeasurement? initialEditMeasurement;

  @override
  ConsumerState<WeightEntrySheet> createState() => _WeightEntrySheetState();
}

class _WeightEntrySheetState extends ConsumerState<WeightEntrySheet> {
  late final TextEditingController _dateController;
  late final TextEditingController _weightController;
  late final TextEditingController _notesController;
  WeightMeasurement? _editingItem;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _editingItem = widget.initialEditMeasurement;
    _dateController = TextEditingController(
      text: _editingItem?.dateKey ?? '2026-04-05',
    );
    _weightController = TextEditingController(
      text: _editingItem != null
          ? _editingItem!.weightKg.toStringAsFixed(1)
          : '74.1',
    );
    _notesController = TextEditingController(
      text: _editingItem?.notes ?? '',
    );
  }

  @override
  void dispose() {
    _dateController.dispose();
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _populateForEdit(WeightMeasurement measurement) {
    setState(() {
      _editingItem = measurement;
      _dateController.text = measurement.dateKey;
      _weightController.text = measurement.weightKg.toStringAsFixed(1);
      _notesController.text = measurement.notes ?? '';
      _errorText = null;
    });
  }

  Future<void> _submit(AppLocalizations l10n) async {
    final dateKey = _dateController.text.trim();
    final parsedWeight = double.tryParse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    if (!WeightTrendCalculator.isValidDateKey(dateKey) ||
        !WeightTrendCalculator.isValidWeightKg(parsedWeight)) {
      setState(() {
        _errorText = l10n.analyticsWeightErrorInvalid;
      });
      return;
    }

    final controller = ref.read(analyticsControllerProvider.notifier);
    final bool ok;
    if (_editingItem == null) {
      ok = await controller.addWeightMeasurement(
        dateKey: dateKey,
        weightKg: parsedWeight!,
        notes: notes,
      );
    } else {
      ok = await controller.updateWeightMeasurement(
        id: _editingItem!.id,
        dateKey: dateKey,
        weightKg: parsedWeight!,
        notes: notes,
      );
    }

    if (!ok) {
      setState(() {
        _errorText = l10n.analyticsWeightErrorDuplicate;
      });
      return;
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final state = ref.watch(analyticsControllerProvider);
    final controller = ref.read(analyticsControllerProvider.notifier);
    final measurements = state.weightHistory.measurements.reversed.toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.analyticsWeightHistoryTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('weight_entry_date_input'),
                controller: _dateController,
                onChanged: (_) => setState(() => _errorText = null),
                decoration: InputDecoration(
                  labelText: l10n.analyticsWeightDateLabel,
                  prefixIcon: const Icon(Icons.calendar_today_rounded),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('weight_entry_kg_input'),
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _errorText = null),
                decoration: InputDecoration(
                  labelText: l10n.analyticsWeightInputLabel,
                  suffixText: 'kg',
                  prefixIcon: const Icon(Icons.monitor_weight_outlined),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('weight_entry_notes_input'),
                controller: _notesController,
                decoration: InputDecoration(
                  labelText: l10n.analyticsWeightNotesHint,
                  prefixIcon: const Icon(Icons.notes_rounded),
                  isDense: true,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  key: const ValueKey('weight_entry_error_text'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('weight_entry_save_button'),
                  onPressed: () => _submit(l10n),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    _editingItem == null
                        ? l10n.analyticsLogWeightAction
                        : l10n.nutritionSaveChangesAction,
                  ),
                ),
              ),
              const Divider(height: 24),
              if (measurements.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.analyticsWeightEmptyState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: measurements.length,
                    itemBuilder: (context, index) {
                      final m = measurements[index];
                      return Container(
                        key: ValueKey('weight_history_item_${m.id}'),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: tokens?.mutedSurface ??
                              colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${m.dateKey} • ${m.weightKg.toStringAsFixed(1)} kg',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (m.notes != null && m.notes!.isNotEmpty)
                                    Text(
                                      m.notes!,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: ValueKey('edit_weight_${m.id}'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _populateForEdit(m),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                            IconButton(
                              key: ValueKey('delete_weight_${m.id}'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  controller.deleteWeightMeasurement(m.id),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
