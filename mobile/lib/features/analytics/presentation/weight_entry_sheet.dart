import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/analytics_controller.dart';
import '../domain/analytics_models.dart';
import '../domain/weight_trend_calculator.dart';

/// Input formatter for `DD/MM/YYYY` dates:
/// - Accepts digits only, capped at 8 digits (`DDMMYYYY`, excluding `/` separators).
/// - Automatically inserts `/` after the 2nd and 4th digits when typing forward
///   (e.g. typing `15` -> `15/`, `1512` -> `15/12/`, `15122026` -> `15/12/2026`).
/// - Allows smooth backspacing across `/` separators without getting stuck.
class DdMmYyyyDateInputFormatter extends TextInputFormatter {
  const DdMmYyyyDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final isDeleting = newValue.text.length < oldValue.text.length;
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) {
      digits = digits.substring(0, 8);
    }

    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      if (i == 1 && (digits.length > 2 || !isDeleting)) {
        buffer.write('/');
      } else if (i == 3 && (digits.length > 4 || !isDeleting)) {
        buffer.write('/');
      }
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Converts ISO `YYYY-MM-DD` to display `DD/MM/YYYY`.
String formatIsoDateToDisplay(String isoDate) {
  final parts = isoDate.trim().split('-');
  if (parts.length == 3 &&
      parts[0].length == 4 &&
      parts[1].length == 2 &&
      parts[2].length == 2) {
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
  return isoDate;
}

/// Parses `DD/MM/YYYY` (or ISO `YYYY-MM-DD` for compatibility) into canonical ISO `YYYY-MM-DD`.
/// Returns `null` if the string does not represent a real calendar date.
String? parseDisplayDateToIso(String raw) {
  final trimmed = raw.trim();
  int? year;
  int? month;
  int? day;

  final dmyMatch = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(trimmed);
  if (dmyMatch != null) {
    day = int.tryParse(dmyMatch.group(1)!);
    month = int.tryParse(dmyMatch.group(2)!);
    year = int.tryParse(dmyMatch.group(3)!);
  } else {
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (isoMatch != null) {
      year = int.tryParse(isoMatch.group(1)!);
      month = int.tryParse(isoMatch.group(2)!);
      day = int.tryParse(isoMatch.group(3)!);
    }
  }

  if (year == null || month == null || day == null) {
    return null;
  }
  if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }

  final dt = DateTime.utc(year, month, day);
  if (dt.year != year || dt.month != month || dt.day != day) {
    return null;
  }
  return '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}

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

  static String _isoFromDate(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _editingItem = widget.initialEditMeasurement;
    final isDevMode = ref.read(caloriDevelopmentModeProvider) && !kReleaseMode;
    final analyticsState = ref.read(analyticsControllerProvider);

    final String initialDisplayDate;
    if (_editingItem != null) {
      initialDisplayDate = formatIsoDateToDisplay(_editingItem!.dateKey);
    } else if (isDevMode) {
      // Dev/test fixture default (unlogged date before 2026-04-06 reference)
      initialDisplayDate = '05/04/2026';
    } else {
      initialDisplayDate = formatIsoDateToDisplay(
        _isoFromDate(DateTime.now()),
      );
    }

    final String initialWeight;
    if (_editingItem != null) {
      initialWeight = _editingItem!.weightKg.toStringAsFixed(1);
    } else if (isDevMode) {
      initialWeight = '74.1';
    } else if (analyticsState.weightHistory.measurements.isNotEmpty) {
      initialWeight = analyticsState.weightHistory.measurements.last.weightKg
          .toStringAsFixed(1);
    } else {
      initialWeight = '';
    }

    _dateController = TextEditingController(text: initialDisplayDate);
    _weightController = TextEditingController(text: initialWeight);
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
      _dateController.text = formatIsoDateToDisplay(measurement.dateKey);
      _weightController.text = measurement.weightKg.toStringAsFixed(1);
      _notesController.text = measurement.notes ?? '';
      _errorText = null;
    });
  }

  Future<void> _submit(AppLocalizations l10n, String languageCode) async {
    final isTr = languageCode == 'tr';
    final isDevMode = ref.read(caloriDevelopmentModeProvider) && !kReleaseMode;
    final analyticsState = ref.read(analyticsControllerProvider);

    final dateKey = parseDisplayDateToIso(_dateController.text);
    final parsedWeight = double.tryParse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    if (dateKey == null || !WeightTrendCalculator.isValidWeightKg(parsedWeight)) {
      setState(() {
        _errorText = isTr
            ? 'Geçerli bir tarih (GG/AA/YYYY) ve kilo (30–300 kg) girin.'
            : 'Enter a valid date (DD/MM/YYYY) and weight (30–300 kg).';
      });
      return;
    }

    final maxAllowedDateKey = isDevMode
        ? _isoFromDate(analyticsState.referenceDate)
        : _isoFromDate(DateTime.now());
    if (dateKey.compareTo(maxAllowedDateKey) > 0) {
      setState(() {
        _errorText = isTr
            ? 'Gelecek bir tarih giremezsiniz.'
            : 'You cannot enter a future date.';
      });
      return;
    }

    final hasDuplicate = analyticsState.weightHistory.measurements.any(
      (m) => m.dateKey == dateKey && m.id != _editingItem?.id,
    );
    if (hasDuplicate) {
      setState(() {
        _errorText = l10n.analyticsWeightErrorDuplicate;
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
      final err = controller.lastWeightError;
      setState(() {
        if (err == 'duplicate' ||
            (err != null && err.toLowerCase().contains('409'))) {
          _errorText = l10n.analyticsWeightErrorDuplicate;
        } else {
          _errorText = isTr
              ? 'Kilo ölçümü kaydedilemedi. Bağlantınızı kontrol edip tekrar deneyin.'
              : 'Could not save weight measurement. Check your connection and try again.';
        }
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
    final languageCode = Localizations.localeOf(context).languageCode;
    final isTr = languageCode == 'tr';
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
                keyboardType: TextInputType.number,
                inputFormatters: const [DdMmYyyyDateInputFormatter()],
                onChanged: (_) => setState(() => _errorText = null),
                decoration: InputDecoration(
                  labelText: isTr
                      ? 'Ölçüm Tarihi (GG/AA/YYYY)'
                      : 'Measurement Date (DD/MM/YYYY)',
                  hintText: '15/12/2026',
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
                  hintText: '75.0',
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
                  onPressed: () => _submit(l10n, languageCode),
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
                                    '${formatIsoDateToDisplay(m.dateKey)} • ${m.weightKg.toStringAsFixed(1)} kg',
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
