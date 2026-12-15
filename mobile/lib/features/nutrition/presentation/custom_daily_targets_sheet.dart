import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../application/custom_daily_targets_controller.dart';
import '../domain/nutrition_calculator.dart';

/// Modal bottom sheet allowing users to enter custom daily calorie & macro targets
/// (or toggle an extra +200 kcal active/match day boost) and revert to automatic formula anytime.
class CustomDailyTargetsSheet extends ConsumerStatefulWidget {
  const CustomDailyTargetsSheet({
    super.key,
    required this.autoCalculatedTargets,
  });

  final DailyNutritionTargets? autoCalculatedTargets;

  @override
  ConsumerState<CustomDailyTargetsSheet> createState() =>
      _CustomDailyTargetsSheetState();
}

class _CustomDailyTargetsSheetState
    extends ConsumerState<CustomDailyTargetsSheet> {
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;
  late bool _isCustomEnabled;
  late bool _isActiveDayBoost;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final current = ref.read(customDailyTargetsProvider);
    final auto = widget.autoCalculatedTargets;
    _isCustomEnabled = current.isCustomEnabled;
    _isActiveDayBoost = current.isActiveDayBoost;

    final initCal = current.caloriesKcal ?? auto?.caloriesKcal ?? 2200.0;
    final initPro = current.proteinGrams ?? auto?.proteinGrams ?? 175.0;
    final initCarb = current.carbsGrams ?? auto?.carbsGrams ?? 230.0;
    final initFat = current.fatGrams ?? auto?.fatGrams ?? 65.0;

    _caloriesController =
        TextEditingController(text: initCal.toStringAsFixed(0));
    _proteinController =
        TextEditingController(text: initPro.toStringAsFixed(0));
    _carbsController =
        TextEditingController(text: initCarb.toStringAsFixed(0));
    _fatController = TextEditingController(text: initFat.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  Future<void> _save(bool isTr) async {
    final notifier = ref.read(customDailyTargetsProvider.notifier);
    if (!_isCustomEnabled) {
      await notifier.resetToAutomatic(keepActiveDayBoost: false);
      if (_isActiveDayBoost) {
        await notifier.setActiveDayBoost(true);
      }
      if (mounted) Navigator.of(context).pop(true);
      return;
    }

    double? parseNum(String raw) =>
        double.tryParse(raw.trim().replaceAll(',', '.'));

    final kcal = parseNum(_caloriesController.text);
    final pro = parseNum(_proteinController.text);
    final carb = parseNum(_carbsController.text);
    final fat = parseNum(_fatController.text);

    if (kcal == null || kcal < 1000 || kcal > 8000) {
      setState(() {
        _errorText = isTr
            ? 'Kalori hedefi 1000 ile 8000 kcal arasında olmalıdır.'
            : 'Calorie target must be between 1000 and 8000 kcal.';
      });
      return;
    }
    if (pro == null ||
        pro < 0 ||
        carb == null ||
        carb < 0 ||
        fat == null ||
        fat < 0) {
      setState(() {
        _errorText = isTr
            ? 'Protein, karbonhidrat ve yağ için geçerli değerler girin.'
            : 'Enter valid values for protein, carbs, and fat.';
      });
      return;
    }

    await notifier.saveCustomTargets(
      caloriesKcal: kcal,
      proteinGrams: pro,
      carbsGrams: carb,
      fatGrams: fat,
      isActiveDayBoost: _isActiveDayBoost,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    final auto = widget.autoCalculatedTargets;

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
                      isTr
                          ? 'Günlük Kalori & Makro Hedefi'
                          : 'Daily Calorie & Macro Target',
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
              const SizedBox(height: 6),
              if (auto != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTr
                            ? 'Profiline Göre Otomatik Hesaplama'
                            : 'Automatic Profile Calculation',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${auto.caloriesKcal.toStringAsFixed(0)} kcal • '
                        'P ${auto.proteinGrams.toStringAsFixed(0)}g • '
                        '${isTr ? 'K' : 'C'} ${auto.carbsGrams.toStringAsFixed(0)}g • '
                        '${isTr ? 'Y' : 'F'} ${auto.fatGrams.toStringAsFixed(0)}g',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                key: const ValueKey('custom_targets_enable_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isTr ? 'Özel Hedef Kullan (Elle Gir)' : 'Use Custom Target',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isTr
                      ? 'Diyetisyen veya kendi planındaki kalori/makro değerlerini uygula'
                      : 'Override automatic calculation with your own numbers',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: _isCustomEnabled,
                onChanged: (v) => setState(() {
                  _isCustomEnabled = v;
                  _errorText = null;
                }),
              ),
              if (_isCustomEnabled) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('custom_target_kcal_input'),
                  controller: _caloriesController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: false,
                  ),
                  onChanged: (_) => setState(() => _errorText = null),
                  decoration: InputDecoration(
                    labelText: isTr ? 'Günlük Kalori (kcal)' : 'Daily Calories (kcal)',
                    suffixText: 'kcal',
                    prefixIcon: const Icon(Icons.local_fire_department_outlined),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('custom_target_protein_input'),
                        controller: _proteinController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                        onChanged: (_) => setState(() => _errorText = null),
                        decoration: InputDecoration(
                          labelText: isTr ? 'Protein (g)' : 'Protein (g)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('custom_target_carbs_input'),
                        controller: _carbsController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                        onChanged: (_) => setState(() => _errorText = null),
                        decoration: InputDecoration(
                          labelText: isTr ? 'Karb (g)' : 'Carbs (g)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('custom_target_fat_input'),
                        controller: _fatController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                        onChanged: (_) => setState(() => _errorText = null),
                        decoration: InputDecoration(
                          labelText: isTr ? 'Yağ (g)' : 'Fat (g)',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                key: const ValueKey('custom_targets_active_day_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isTr
                      ? 'Ekstra Spor / Halı Saha Günü (+200 kcal)'
                      : 'Extra Activity / Match Day (+200 kcal)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isTr
                      ? 'Yoğun maç veya kardiyo günlerinde hedefe +200 kcal (+50g karb) ekler'
                      : 'Adds +200 kcal (+50g carbs) on high-output days',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: _isActiveDayBoost,
                onChanged: (v) => setState(() => _isActiveDayBoost = v),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 6),
                Text(
                  _errorText!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_isCustomEnabled)
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('custom_targets_reset_button'),
                        onPressed: () async {
                          await ref
                              .read(customDailyTargetsProvider.notifier)
                              .resetToAutomatic();
                          if (context.mounted) Navigator.of(context).pop(true);
                        },
                        child: Text(isTr ? 'Otomatiğe Dön' : 'Use Auto'),
                      ),
                    ),
                  if (_isCustomEnabled) const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const ValueKey('custom_targets_save_button'),
                      onPressed: () => _save(isTr),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(isTr ? 'Hedefi Kaydet' : 'Save Target'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
