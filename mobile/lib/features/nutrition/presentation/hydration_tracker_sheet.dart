import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/local_notification_service.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../../companion/domain/companion_models.dart';
import '../../companion/presentation/kibo_character_avatar.dart';
import '../application/hydration_settings_controller.dart';
import '../application/nutrition_controller.dart';

/// Rich customizable daily hydration bottom sheet featuring a circular progress
/// ring (matching CALORI's calorie & macro rings), customizable container presets,
/// weight/activity-aware targets, smart reminders, intraday log history, and streak.
class HydrationTrackerSheet extends ConsumerStatefulWidget {
  const HydrationTrackerSheet({
    super.key,
    this.weightKg,
    this.hasActiveWorkoutOrActivity = false,
  });

  final double? weightKg;
  final bool hasActiveWorkoutOrActivity;

  static Future<void> show(
    BuildContext context, {
    double? weightKg,
    bool hasActiveWorkoutOrActivity = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => HydrationTrackerSheet(
        weightKg: weightKg,
        hasActiveWorkoutOrActivity: hasActiveWorkoutOrActivity,
      ),
    );
  }

  @override
  ConsumerState<HydrationTrackerSheet> createState() =>
      _HydrationTrackerSheetState();
}

class _HydrationTrackerSheetState extends ConsumerState<HydrationTrackerSheet> {
  final TextEditingController _customAmountController = TextEditingController();
  final TextEditingController _customTargetController = TextEditingController();
  final TextEditingController _newPresetLabelController =
      TextEditingController();
  final TextEditingController _newPresetMlController = TextEditingController();

  bool _showSettingsTab = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(hydrationSettingsProvider);
    _customTargetController.text = settings.customTargetMl.toString();
  }

  @override
  void dispose() {
    _customAmountController.dispose();
    _customTargetController.dispose();
    _newPresetLabelController.dispose();
    _newPresetMlController.dispose();
    super.dispose();
  }

  IconData _iconForPreset(String iconName) {
    switch (iconName) {
      case 'cup':
        return Icons.local_cafe_outlined;
      case 'bottle':
        return Icons.water_drop_rounded;
      case 'flask':
        return Icons.sports_bar_outlined;
      default:
        return Icons.local_drink_outlined;
    }
  }

  Future<void> _syncNotifications({
    required HydrationSettingsState settings,
    required int currentWaterMl,
    required int targetMl,
    required String languageCode,
  }) async {
    await ref.read(localNotificationServiceProvider).syncHydrationSchedule(
          enabled: settings.remindersEnabled,
          startHour: settings.reminderStartHour,
          endHour: settings.reminderEndHour,
          intervalHours: settings.reminderIntervalHours,
          goalReachedToday: currentWaterMl >= targetMl && targetMl > 0,
          muteWhenGoalReached: settings.muteWhenGoalReached,
          languageCode: languageCode,
        );
  }

  Future<void> _logWaterDelta(
    int deltaMl, {
    String? label,
    required int targetMl,
    required String languageCode,
  }) async {
    final nutritionState = ref.read(nutritionControllerProvider);
    final newTotal = await ref
        .read(nutritionControllerProvider.notifier)
        .addWaterMl(deltaMl, targetMl: targetMl);
    if (newTotal == null) return;

    await ref.read(hydrationSettingsProvider.notifier).recordIntakeEvent(
          dateKey: nutritionState.selectedDateKey,
          amountMl: deltaMl,
          newTotalMl: newTotal,
          effectiveTargetMl: targetMl,
          label: label,
        );

    final updatedSettings = ref.read(hydrationSettingsProvider);
    await _syncNotifications(
      settings: updatedSettings,
      currentWaterMl: newTotal,
      targetMl: targetMl,
      languageCode: languageCode,
    );
  }

  Future<void> _resetToday({
    required int targetMl,
    required String languageCode,
  }) async {
    final dateKey = ref.read(nutritionControllerProvider).selectedDateKey;
    await ref.read(nutritionControllerProvider.notifier).resetWaterIntake();
    await ref.read(hydrationSettingsProvider.notifier).clearDateLogs(dateKey);
    final updatedSettings = ref.read(hydrationSettingsProvider);
    await _syncNotifications(
      settings: updatedSettings,
      currentWaterMl: 0,
      targetMl: targetMl,
      languageCode: languageCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final isTr = languageCode == 'tr';

    final nutritionState = ref.watch(nutritionControllerProvider);
    final settings = ref.watch(hydrationSettingsProvider);
    final settingsController = ref.read(hydrationSettingsProvider.notifier);

    final waterMl = nutritionState.dailySummary.waterIntakeMl;
    final targetMl = settings.resolveEffectiveTargetMl(
      weightKg: widget.weightKg,
      hasActiveWorkoutOrActivity: widget.hasActiveWorkoutOrActivity,
    );
    final progress = targetMl > 0 ? (waterMl / targetMl).clamp(0.0, 1.0) : 0.0;
    final remainingMl = (targetMl - waterMl).clamp(0, targetMl);
    final goalReached = waterMl >= targetMl && targetMl > 0;
    final streak = settings.currentStreakDays(nutritionState.selectedDateKey);
    final todayLogs = settings.logsForDate(nutritionState.selectedDateKey);
    final hydrationAccent = tokens?.hydrationAccent ?? colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Icon(Icons.water_drop_rounded, color: hydrationAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isTr ? 'Günlük Su Takibi' : 'Daily Hydration',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (streak > 0)
                  Container(
                    key: const ValueKey('hydration_streak_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: hydrationAccent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isTr ? '🔥 $streak gün seri' : '🔥 $streak d streak',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: hydrationAccent,
                      ),
                    ),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Hero Circular Ring Card (matching Calorie & Macro ring style)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tokens?.mutedSurface.withValues(alpha: 0.65) ??
                    colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  KiboCharacterSlot(
                    key: const ValueKey('hydration_sheet_kibo_avatar'),
                    animationState: goalReached
                        ? KiboAnimationState.happy
                        : KiboAnimationState.encouraging,
                    expression: goalReached
                        ? KiboFacialExpression.cheerful
                        : KiboFacialExpression.motivating,
                    isHydrationMode: !goalReached,
                    size: 64,
                  ),
                  const SizedBox(width: 12),
                  CaloriRingGauge(
                    key: const ValueKey('hydration_sheet_ring_gauge'),
                    progress: progress,
                    color: hydrationAccent,
                    trackColor: colorScheme.surface,
                    size: 104,
                    strokeWidth: 10,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(waterMl / 1000.0).toStringAsFixed(2)} L',
                          key: const ValueKey('hydration_sheet_consumed_value'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '${(progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: hydrationAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTr ? 'Günlük Hedef' : 'Daily Target',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '$targetMl ml',
                          key: const ValueKey('hydration_sheet_target_value'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (settings.activeDayBoostEnabled &&
                            widget.hasActiveWorkoutOrActivity) ...[
                          const SizedBox(height: 2),
                          Text(
                            isTr
                                ? '+${settings.activeDayBoostMl} ml aktif gün desteği'
                                : '+${settings.activeDayBoostMl} ml active day boost',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: hydrationAccent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          goalReached
                              ? (isTr
                                  ? 'Harika! Günlük su hedefine ulaştın.'
                                  : 'Great job! Daily hydration goal reached.')
                              : (isTr
                                  ? 'Hedefe $remainingMl ml kaldı'
                                  : '$remainingMl ml left to goal'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: goalReached
                                ? hydrationAccent
                                : colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Tab Switcher: Quick Log vs Customize
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    key: const ValueKey('hydration_tab_log'),
                    label: Center(
                      child: Text(isTr ? 'Hızlı Ekle' : 'Quick Log'),
                    ),
                    selected: !_showSettingsTab,
                    onSelected: (_) => setState(() => _showSettingsTab = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    key: const ValueKey('hydration_tab_settings'),
                    label: Center(
                      child: Text(
                        isTr ? 'Hedef & Hatırlatıcı' : 'Goal & Reminders',
                      ),
                    ),
                    selected: _showSettingsTab,
                    onSelected: (_) => setState(() => _showSettingsTab = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            if (!_showSettingsTab) ...[
              Text(
                isTr ? 'Kap Kısayolları' : 'Container Shortcuts',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in settings.presets)
                    FilledButton.tonalIcon(
                      key: ValueKey('hydration_preset_${preset.id}'),
                      onPressed: () => _logWaterDelta(
                        preset.amountMl,
                        label: preset.localizedLabel(languageCode),
                        targetMl: targetMl,
                        languageCode: languageCode,
                      ),
                      icon: Icon(_iconForPreset(preset.iconName), size: 18),
                      label: Text(
                        '${preset.localizedLabel(languageCode)} (+${preset.amountMl} ml)',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Custom ml input + Undo/Reset row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('hydration_custom_ml_input'),
                      controller: _customAmountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isTr ? 'Özel miktar' : 'Custom amount',
                        suffixText: 'ml',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('hydration_custom_ml_add_button'),
                    onPressed: () {
                      final amount = int.tryParse(
                        _customAmountController.text.trim(),
                      );
                      if (amount == null || amount <= 0 || amount > 5000) {
                        return;
                      }
                      _customAmountController.clear();
                      _logWaterDelta(
                        amount,
                        label: isTr ? 'Özel' : 'Custom',
                        targetMl: targetMl,
                        languageCode: languageCode,
                      );
                    },
                    child: Text(isTr ? 'Ekle' : 'Add'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('hydration_undo_button'),
                      onPressed: waterMl > 0
                          ? () {
                              final undoAmount = todayLogs.isNotEmpty
                                  ? todayLogs.last.amountMl
                                  : 250;
                              _logWaterDelta(
                                -undoAmount,
                                targetMl: targetMl,
                                languageCode: languageCode,
                              );
                            }
                          : null,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(isTr ? 'Geri Al' : 'Undo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const ValueKey('hydration_sheet_reset_button'),
                    onPressed: waterMl > 0
                        ? () => _resetToday(
                              targetMl: targetMl,
                              languageCode: languageCode,
                            )
                        : null,
                    child: Text(isTr ? 'Sıfırla' : 'Reset'),
                  ),
                ],
              ),

              if (todayLogs.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  isTr ? 'Bugünkü Su Geçmişi' : 'Today\'s Log',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final entry in todayLogs.reversed.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(
                          Icons.water_drop_outlined,
                          size: 15,
                          color: hydrationAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${entry.label ?? (isTr ? 'Su' : 'Water')} • +${entry.amountMl} ml',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (entry.timestamp != null)
                          Text(
                            '${entry.timestamp!.hour.toString().padLeft(2, '0')}:'
                            '${entry.timestamp!.minute.toString().padLeft(2, '0')}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ] else ...[
              // Settings Tab: Target + Active Day Boost + Smart Reminders + Custom Presets
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isTr ? 'Özel Günlük Su Hedefi' : 'Custom Daily Water Target',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  settings.isCustomTargetEnabled
                      ? '${settings.customTargetMl} ml'
                      : (isTr
                          ? 'Otomatik (${HydrationSettingsState.recommendedTargetMlForWeight(widget.weightKg)} ml)'
                          : 'Automatic (${HydrationSettingsState.recommendedTargetMlForWeight(widget.weightKg)} ml)'),
                ),
                value: settings.isCustomTargetEnabled,
                onChanged: (value) =>
                    settingsController.setCustomTarget(enabled: value),
              ),
              if (settings.isCustomTargetEnabled) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final presetTarget in const [2000, 2500, 3000, 3500, 4000])
                      ChoiceChip(
                        key: ValueKey('hydration_target_preset_$presetTarget'),
                        label: Text('$presetTarget ml'),
                        selected: settings.customTargetMl == presetTarget,
                        onSelected: (_) {
                          _customTargetController.text = '$presetTarget';
                          settingsController.setCustomTarget(
                            enabled: true,
                            targetMl: presetTarget,
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('hydration_custom_target_input'),
                        controller: _customTargetController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: isTr ? 'Hedef (ml)' : 'Target (ml)',
                          suffixText: 'ml',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () {
                        final parsed = int.tryParse(
                          _customTargetController.text.trim(),
                        );
                        if (parsed == null || parsed < 500 || parsed > 12000) {
                          return;
                        }
                        settingsController.setCustomTarget(
                          enabled: true,
                          targetMl: parsed,
                        );
                      },
                      child: Text(isTr ? 'Kaydet' : 'Save'),
                    ),
                  ],
                ),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isTr
                      ? 'Aktif / Spor Günlerinde +500 ml'
                      : '+500 ml on Active / Workout Days',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                value: settings.activeDayBoostEnabled,
                onChanged: settingsController.setActiveDayBoost,
              ),
              const Divider(height: 20),

              // Smart Reminders
              SwitchListTile.adaptive(
                key: const ValueKey('hydration_reminders_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isTr ? 'Akıllı Su Hatırlatıcıları' : 'Smart Water Reminders',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isTr
                      ? '${settings.reminderStartHour.toString().padLeft(2, '0')}:00 – '
                        '${settings.reminderEndHour.toString().padLeft(2, '0')}:00 • '
                        'Her ${settings.reminderIntervalHours} saatte bir'
                      : '${settings.reminderStartHour.toString().padLeft(2, '0')}:00 – '
                        '${settings.reminderEndHour.toString().padLeft(2, '0')}:00 • '
                        'Every ${settings.reminderIntervalHours}h',
                ),
                value: settings.remindersEnabled,
                onChanged: (enabled) async {
                  await settingsController.updateReminderSettings(
                    enabled: enabled,
                  );
                  await _syncNotifications(
                    settings: ref.read(hydrationSettingsProvider),
                    currentWaterMl: waterMl,
                    targetMl: targetMl,
                    languageCode: languageCode,
                  );
                },
              ),
              if (settings.remindersEnabled) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final hours in const [1, 2, 3])
                      ChoiceChip(
                        label: Text(isTr ? 'Her $hours saat' : 'Every ${hours}h'),
                        selected: settings.reminderIntervalHours == hours,
                        onSelected: (_) async {
                          await settingsController.updateReminderSettings(
                            intervalHours: hours,
                          );
                          await _syncNotifications(
                            settings: ref.read(hydrationSettingsProvider),
                            currentWaterMl: waterMl,
                            targetMl: targetMl,
                            languageCode: languageCode,
                          );
                        },
                      ),
                  ],
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    isTr
                        ? 'Hedefe ulaşınca bugün sustur'
                        : 'Mute today once goal is reached',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: settings.muteWhenGoalReached,
                  onChanged: (mute) async {
                    await settingsController.updateReminderSettings(
                      muteWhenGoalReached: mute,
                    );
                    await _syncNotifications(
                      settings: ref.read(hydrationSettingsProvider),
                      currentWaterMl: waterMl,
                      targetMl: targetMl,
                      languageCode: languageCode,
                    );
                  },
                ),
              ],
              const Divider(height: 20),

              // Add Custom Container Preset
              Text(
                isTr ? 'Yeni Kap Ekle' : 'Add Custom Container',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _newPresetLabelController,
                      decoration: InputDecoration(
                        labelText: isTr ? 'Kap adı (ör. Termos)' : 'Name',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _newPresetMlController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'ml',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () {
                      final ml = int.tryParse(
                        _newPresetMlController.text.trim(),
                      );
                      final label = _newPresetLabelController.text.trim();
                      if (label.isEmpty || ml == null || ml <= 0) return;
                      settingsController.addCustomPreset(
                        label: label,
                        amountMl: ml,
                      );
                      _newPresetLabelController.clear();
                      _newPresetMlController.clear();
                    },
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
