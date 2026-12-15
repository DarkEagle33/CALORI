import 'package:flutter/material.dart';

import '../../../core/theme/calori_theme_palette.dart';

/// Training Utility Tools modal with two tabs:
/// 1) 1RM (One-Rep Max) Calculator with working percentage table
/// 2) Barbell Plate Calculator showing exact plates per side visually
class WorkoutToolsSheet extends StatefulWidget {
  const WorkoutToolsSheet({super.key});

  @override
  State<WorkoutToolsSheet> createState() => _WorkoutToolsSheetState();
}

class _WorkoutToolsSheetState extends State<WorkoutToolsSheet> {
  int _selectedTab = 0; // 0 = 1RM, 1 = Plate Calculator

  // 1RM inputs
  final TextEditingController _weightController =
      TextEditingController(text: '80');
  final TextEditingController _repsController =
      TextEditingController(text: '6');

  // Plate calculator inputs
  final TextEditingController _targetBarWeightController =
      TextEditingController(text: '80');
  double _barWeightKg = 20.0;

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _targetBarWeightController.dispose();
    super.dispose();
  }

  double? _calculate1Rm() {
    final w = double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    final r = int.tryParse(_repsController.text.trim());
    if (w == null || w <= 0 || r == null || r <= 0 || r > 30) return null;
    if (r == 1) return w;
    final epley = w * (1 + r / 30.0);
    final brzycki = r < 37 ? w * (36.0 / (37.0 - r)) : epley;
    return (epley + brzycki) / 2.0;
  }

  List<double> _calculatePlatesPerSide(double totalKg, double barKg) {
    if (totalKg <= barKg) return const [];
    var remaining = (totalKg - barKg) / 2.0;
    const available = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
    final result = <double>[];
    for (final plate in available) {
      while (remaining + 0.001 >= plate) {
        result.add(plate);
        remaining -= plate;
      }
    }
    return result;
  }

  Color _colorForPlate(double kg) {
    if (kg >= 25) return const Color(0xFFC62828);
    if (kg >= 20) return const Color(0xFF1565C0);
    if (kg >= 15) return const Color(0xFFF9A825);
    if (kg >= 10) return const Color(0xFF2E7D32);
    if (kg >= 5) return const Color(0xFF5D4037);
    return const Color(0xFF607D8B);
  }

  double _heightForPlate(double kg) {
    if (kg >= 20) return 68;
    if (kg >= 15) return 60;
    if (kg >= 10) return 52;
    if (kg >= 5) return 42;
    if (kg >= 2.5) return 34;
    return 28;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    final oneRm = _calculate1Rm();
    final targetTotal = double.tryParse(
          _targetBarWeightController.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    final platesPerSide = _calculatePlatesPerSide(targetTotal, _barWeightKg);
    final achievedTotal =
        _barWeightKg + platesPerSide.fold<double>(0.0, (a, b) => a + b) * 2;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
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
                      isTr ? 'Antrenman Araçları' : 'Training Tools',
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const ValueKey('workout_tool_tab_1rm'),
                    avatar: const Icon(Icons.calculate_outlined, size: 16),
                    label: Text(isTr ? '1RM Hesaplayıcı' : '1RM Calculator'),
                    selected: _selectedTab == 0,
                    onSelected: (_) => setState(() => _selectedTab = 0),
                  ),
                  ChoiceChip(
                    key: const ValueKey('workout_tool_tab_plates'),
                    avatar: const Icon(Icons.fitness_center_rounded, size: 16),
                    label: Text(isTr ? 'Plaka Hesaplayıcı' : 'Plate Calculator'),
                    selected: _selectedTab == 1,
                    onSelected: (_) => setState(() => _selectedTab = 1),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_selectedTab == 0) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: isTr ? 'Ağırlık (kg)' : 'Weight (kg)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _repsController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: isTr ? 'Tekrar' : 'Reps',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isTr
                            ? 'Tahmini Maksimum Tekrar (1RM)'
                            : 'Estimated One-Rep Max (1RM)',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        oneRm != null ? '${oneRm.toStringAsFixed(1)} kg' : '--',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (oneRm != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens?.mutedSurface ??
                          colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        for (final row in <(int, String)>[
                          (95, '2 tekrar'),
                          (90, '4 tekrar'),
                          (85, '6 tekrar'),
                          (80, '8 tekrar'),
                          (75, '10 tekrar'),
                          (70, '12 tekrar'),
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 48,
                                  child: Text(
                                    '%${row.$1}',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    isTr ? row.$2 : row.$2.replaceAll('tekrar', 'reps'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(oneRm * row.$1 / 100.0).toStringAsFixed(1)} kg',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ] else ...[
                TextField(
                  controller: _targetBarWeightController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isTr
                        ? 'Hedef Toplam Ağırlık (kg)'
                        : 'Target Total Weight (kg)',
                    suffixText: 'kg',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final bar in [20.0, 15.0, 10.0])
                      ChoiceChip(
                        label: Text(
                          isTr
                              ? 'Bar ${bar.toStringAsFixed(0)} kg'
                              : '${bar.toStringAsFixed(0)} kg Bar',
                        ),
                        selected: _barWeightKg == bar,
                        onSelected: (_) => setState(() => _barWeightKg = bar),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isTr
                            ? 'Barın HER İKİ TARAFINA takılacak plakalar'
                            : 'Plates to load on EACH SIDE of the bar',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Visual Barbell Sleeve Preview
                      SizedBox(
                        height: 76,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 46,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.45),
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(5),
                                ),
                              ),
                            ),
                            Container(
                              width: 8,
                              height: 22,
                              color: colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.65),
                            ),
                            if (platesPerSide.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  isTr ? 'Sadece boş bar' : 'Empty bar only',
                                  style: theme.textTheme.bodySmall,
                                ),
                              )
                            else
                              for (final p in platesPerSide)
                                Container(
                                  margin: const EdgeInsets.only(left: 3),
                                  width: p >= 15 ? 20 : 16,
                                  height: _heightForPlate(p),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _colorForPlate(p),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Text(
                                      p % 1 == 0
                                          ? p.toStringAsFixed(0)
                                          : '$p',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            Container(
                              width: 24,
                              height: 10,
                              margin: const EdgeInsets.only(left: 2),
                              decoration: BoxDecoration(
                                color: colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.45),
                                borderRadius: const BorderRadius.horizontal(
                                  right: Radius.circular(5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        platesPerSide.isEmpty
                            ? '${_barWeightKg.toStringAsFixed(0)} kg'
                            : '${platesPerSide.map((p) => p % 1 == 0 ? '${p.toStringAsFixed(0)}kg' : '${p}kg').join(' + ')}  '
                                '(${isTr ? 'Toplam' : 'Total'}: ${achievedTotal.toStringAsFixed(1)} kg)',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
