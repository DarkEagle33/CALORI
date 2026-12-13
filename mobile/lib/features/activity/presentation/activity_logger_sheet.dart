import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../application/activity_controller.dart';
import '../domain/activity_models.dart';

/// Modal bottom sheet to log a new activity or edit an existing one.
class ActivityLoggerSheet extends ConsumerStatefulWidget {
  const ActivityLoggerSheet({
    super.key,
    this.initialActivity,
    this.initialDateKey,
  });

  final DailyActivity? initialActivity;
  final String? initialDateKey;

  static Future<void> show(
    BuildContext context, {
    DailyActivity? activity,
    String? dateKey,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ActivityLoggerSheet(
        initialActivity: activity,
        initialDateKey: dateKey,
      ),
    );
  }

  @override
  ConsumerState<ActivityLoggerSheet> createState() => _ActivityLoggerSheetState();
}

class _ActivityLoggerSheetState extends ConsumerState<ActivityLoggerSheet> {
  late ActivityCategory _category;
  late TextEditingController _labelController;
  late TextEditingController _durationController;
  late TextEditingController _kcalController;
  String? _selectedSportCode;
  bool _isSaving = false;
  String? _errorMessage;

  static const List<String> _sportCodes = [
    'running',
    'cycling_outdoor',
    'cycling_indoor',
    'swimming',
    'football',
    'basketball',
    'volleyball',
    'tennis',
    'badminton',
    'yoga',
    'pilates',
    'martial_arts',
    'dance',
    'hiking',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    final init = widget.initialActivity;
    _category = init?.category ?? ActivityCategory.walking;
    _selectedSportCode = init?.sportCode;

    final initialLabel = init?.activityLabel ?? _category.defaultLabelEn;
    _labelController = TextEditingController(text: initialLabel);
    _durationController = TextEditingController(
      text: init != null ? init.durationMinutes.toString() : '30',
    );
    _kcalController = TextEditingController(
      text: init?.grossEnergyKcal != null ? init!.grossEnergyKcal!.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _labelController.dispose();
    _durationController.dispose();
    _kcalController.dispose();
    super.dispose();
  }

  void _onCategoryChanged(ActivityCategory newCat) {
    setState(() {
      _category = newCat;
      // If user hasn't customized the label or it's a default, update label
      final isDefaultLabel = ActivityCategory.values.any((c) =>
          c.defaultLabelEn == _labelController.text ||
          c.defaultLabelTr == _labelController.text);
      if (_labelController.text.isEmpty || isDefaultLabel) {
        _labelController.text = newCat.defaultLabelEn;
      }
      if (newCat != ActivityCategory.sport && newCat != ActivityCategory.cardio) {
        _selectedSportCode = null;
      }
    });
  }

  Future<void> _handleSave() async {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      setState(() => _errorMessage = 'Activity label is required.');
      return;
    }

    final duration = int.tryParse(_durationController.text.trim());
    if (duration == null || duration <= 0) {
      setState(() => _errorMessage = 'Duration must be greater than 0 minutes.');
      return;
    }

    final kcal = double.tryParse(_kcalController.text.trim());

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final controller = ref.read(activityControllerProvider.notifier);

      if (widget.initialActivity != null) {
        final updated = widget.initialActivity!.copyWith(
          category: _category,
          sportCode: _selectedSportCode,
          clearSportCode: _selectedSportCode == null,
          activityLabel: label,
          durationMinutes: duration,
          grossEnergyKcal: kcal,
          clearGrossEnergy: kcal == null,
        );
        await controller.updateActivity(updated);
      } else {
        await controller.createActivity(
          category: _category,
          sportCode: _selectedSportCode,
          activityLabel: label,
          durationMinutes: duration,
          grossEnergyKcal: kcal,
          dateKey: widget.initialDateKey,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isEditing = widget.initialActivity != null;

    return Container(
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens?.borderOutline ?? colorScheme.outline.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Sheet title
            Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_note_rounded : Icons.add_circle_outline_rounded,
                  color: colorScheme.primary,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Text(
                  isEditing ? 'Edit Activity' : 'Log Daily Activity',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 1. Category selector chips
            Text(
              'Activity Category',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ActivityCategory.values.map((cat) {
                  final isSelected = _category == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(cat.icon, size: 16, color: isSelected ? colorScheme.onPrimary : colorScheme.primary),
                          const SizedBox(width: 6),
                          Text(cat.defaultLabelEn),
                        ],
                      ),
                      selected: isSelected,
                      onSelected: (val) {
                        if (val) _onCategoryChanged(cat);
                      },
                      selectedColor: colorScheme.primary,
                      labelStyle: TextStyle(
                        color: isSelected ? colorScheme.onPrimary : colorScheme.onSurface,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Sport code dropdown if category is sport or cardio
            if (_category == ActivityCategory.sport || _category == ActivityCategory.cardio) ...[
              Text(
                'Sport / Activity Code',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedSportCode,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  hintText: 'Select sport type (optional)',
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('None / General'),
                  ),
                  ..._sportCodes.map((code) => DropdownMenuItem<String>(
                        value: code,
                        child: Text(code.replaceAll('_', ' ').toUpperCase()),
                      )),
                ],
                onChanged: (val) => setState(() => _selectedSportCode = val),
              ),
              const SizedBox(height: 16),
            ],

            // 3. Activity Label text field
            Text(
              'Activity Name / Label',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _labelController,
              decoration: InputDecoration(
                hintText: 'e.g. Brisk Walking, 5k Run, Badminton Match',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 16),

            // 4. Duration input & quick chips
            Text(
              'Duration (Minutes)',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _durationController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      suffixText: 'min',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 6,
                  children: [15, 30, 45, 60].map((mins) {
                    return ActionChip(
                      label: Text('+$mins'),
                      onPressed: () {
                        final curr = int.tryParse(_durationController.text) ?? 0;
                        _durationController.text = (curr + mins).toString();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 5. Optional Gross Energy (kcal)
            Text(
              'Energy Burned (kcal, optional)',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _kcalController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'e.g. 250 (optional volume metric)',
                suffixText: 'kcal',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 24),

            // 6. Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _handleSave,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isEditing ? 'Save Changes' : 'Record Activity'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
