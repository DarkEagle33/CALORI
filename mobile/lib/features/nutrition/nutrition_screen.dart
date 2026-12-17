import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import '../analytics/application/analytics_controller.dart';
import '../auth/application/auth_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_companion_banner.dart';
import '../onboarding/application/onboarding_controller.dart';
import 'application/custom_daily_targets_controller.dart';
import 'application/hydration_settings_controller.dart';
import 'application/image_acquisition_controller.dart';
import 'application/meal_templates_controller.dart';
import 'application/nutrition_controller.dart';
import 'domain/image_acquisition_models.dart';
import 'domain/nutrition_calculator.dart';
import 'domain/nutrition_models.dart';
import 'presentation/ai_photo_analysis_sheet.dart';
import 'presentation/barcode_scanner_sheet.dart';
import 'presentation/food_search_sheet.dart';
import 'presentation/hydration_tracker_sheet.dart';

/// Complete Nutrition Dashboard, Food Diary, Macronutrient Tracker, and AI Meal Photo Analysis screen.
class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  Future<void> _openFoodSearchSheet(
    BuildContext context, {
    MealCategory initialCategory = MealCategory.dinner,
    bool initialQuickCalorieMode = false,
    bool initialEatingOutMode = false,
    String? initialEatingOutSubFilter,
    bool initialSupplementsMode = false,
    String? initialSupplementSubFilter,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FoodSearchSheet(
        initialCategory: initialCategory,
        initialQuickCalorieMode: initialQuickCalorieMode,
        initialEatingOutMode: initialEatingOutMode,
        initialEatingOutSubFilter: initialEatingOutSubFilter,
        initialSupplementsMode: initialSupplementsMode,
        initialSupplementSubFilter: initialSupplementSubFilter,
      ),
    );
  }

  Future<void> _openEditMealItemSheet(
    BuildContext context,
    MealItem item,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EditMealItemSheet(item: item),
    );
  }

  Future<void> _triggerAiPhotoAnalysis(
    BuildContext context,
    WidgetRef ref, {
    required String sourceType,
  }) async {
    final controller = ref.read(nutritionControllerProvider.notifier);
    final imageController =
        ref.read(imageAcquisitionControllerProvider.notifier);
    final isDevMode =
        ref.read(caloriDevelopmentModeProvider) && !kReleaseMode;

    final source = sourceType.toLowerCase().contains('camera')
        ? ImageAcquisitionSource.camera
        : ImageAcquisitionSource.gallery;

    controller.discardAiEstimate();

    // Trigger platform image acquisition and local sanitization
    final acquisitionFuture = imageController.acquireImage(source);

    // In development mode, trigger the simulated estimate immediately so mock testing flows remain intact.
    // In real authenticated mode, chain AI vision analysis right after local image sanitization succeeds.
    Future<void>? analysisFuture;
    if (isDevMode) {
      analysisFuture = controller.startAiPhotoAnalysis(
        sourceType: sourceType,
        targetCategory: MealCategory.dinner,
      );
    } else {
      analysisFuture = acquisitionFuture.then((acquiredOk) async {
        if (!acquiredOk) {
          return;
        }
        final acquired =
            ref.read(imageAcquisitionControllerProvider).acquiredImage;
        if (acquired == null) {
          return;
        }
        await controller.startAiPhotoAnalysis(
          sourceType: sourceType,
          targetCategory: MealCategory.dinner,
          acquiredImage: acquired,
        );
      });
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AiPhotoAnalysisSheet(),
    );

    await acquisitionFuture;
    await analysisFuture;
  }

  String _formatDateDmy(String isoDateKey) {
    final parts = isoDateKey.split('-');
    if (parts.length == 3) {
      return '${parts[2]}.${parts[1]}.${parts[0]}';
    }
    return isoDateKey;
  }

  ({String label, bool isToday}) _resolveRelativeDayLabel(
    String selectedDateKey, {
    required bool isDevMode,
    required String languageCode,
    required AppLocalizations l10n,
  }) {
    final selected = DateTime.tryParse(selectedDateKey);
    final now = DateTime.now();
    final today = isDevMode
        ? DateTime(2026, 3, 19)
        : DateTime(now.year, now.month, now.day);
    if (selected == null) {
      return (label: l10n.nutritionDateToday, isToday: true);
    }
    final normalizedSelected =
        DateTime(selected.year, selected.month, selected.day);
    final diff = normalizedSelected.difference(today).inDays;
    final isTr = languageCode == 'tr';
    if (diff == 0) {
      return (label: l10n.nutritionDateToday, isToday: true);
    }
    if (diff == -1) {
      return (label: isTr ? 'Dün' : 'Yesterday', isToday: false);
    }
    if (diff == 1) {
      return (label: isTr ? 'Yarın' : 'Tomorrow', isToday: false);
    }
    const monthsTr = [
      'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
      'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
    ];
    const monthsEn = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final mList = isTr ? monthsTr : monthsEn;
    final shortLabel = '${selected.day} ${mList[selected.month - 1]}';
    return (label: shortLabel, isToday: false);
  }

  IconData _iconForCategory(MealCategory category) {
    switch (category) {
      case MealCategory.breakfast:
        return Icons.wb_sunny_outlined;
      case MealCategory.lunch:
        return Icons.lunch_dining_outlined;
      case MealCategory.dinner:
        return Icons.dinner_dining_outlined;
      case MealCategory.snacks:
        return Icons.apple_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final authState = ref.watch(authControllerProvider);
    if (!isDevMode && !authState.isAuthenticated) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;

    final state = ref.watch(nutritionControllerProvider);
    final controller = ref.read(nutritionControllerProvider.notifier);
    final summary = state.dailySummary;
    final totals = summary.dailyTotals;

    double? calorieTarget = summary.optionalCalorieTargetKcal;
    double? proteinTarget = summary.optionalProteinTargetGrams;
    double? carbsTarget;
    double? fatTarget;

    if (!isDevMode) {
      final onboardingState = ref.watch(onboardingControllerProvider);
      final analyticsState = ref.watch(analyticsControllerProvider);
      final customTargetsState = ref.watch(customDailyTargetsProvider);
      final latestWeightKg =
          analyticsState.weightHistory.measurements.isNotEmpty
              ? analyticsState.weightHistory.measurements.last.weightKg
              : onboardingState.completedRecord?.bodyMeasurements.currentWeightKg;
      final autoTargets = DailyNutritionTargetCalculator.calculateFromProfile(
        record: onboardingState.completedRecord,
        latestWeightKg: latestWeightKg,
        overrideCalorieTargetKcal: summary.optionalCalorieTargetKcal,
        overrideProteinTargetGrams: summary.optionalProteinTargetGrams,
      );
      final effectiveTargets =
          customTargetsState.resolveEffectiveTargets(autoTargets);
      if (effectiveTargets != null) {
        calorieTarget = effectiveTargets.caloriesKcal;
        proteinTarget = effectiveTargets.proteinGrams;
        carbsTarget = effectiveTargets.carbsGrams;
        fatTarget = effectiveTargets.fatGrams;
      }
    }

    final remainingCalories = calorieTarget != null
        ? NutritionCalculator.calculateRemainingCalories(
            consumedCaloriesKcal: totals.caloriesKcal,
            optionalCalorieTargetKcal: calorieTarget,
          )
        : null;

    return ListView(
      key: const PageStorageKey<String>('shell_tab_nutrition'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
      children: [
        const KiboCompanionBanner(
          screenContext: KiboCompanionContext.nutrition,
        ),
        const SizedBox(height: 12),

        // Date Selector (DD.MM.YYYY + Synchronized Relative Day Pill)
        Builder(
          builder: (context) {
            final relative = _resolveRelativeDayLabel(
              state.selectedDateKey,
              isDevMode: isDevMode,
              languageCode: languageCode,
              l10n: l10n,
            );
            return Container(
              key: const ValueKey('nutrition_date_selector_card'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: tokens?.cardSurface ?? colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                ),
                boxShadow: [
                  BoxShadow(
                    color: tokens?.softShadow ??
                        Colors.black.withValues(alpha: 0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('nutrition_prev_day_button'),
                    tooltip: l10n.nutritionDatePrevTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.selectPreviousDay,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _formatDateDmy(state.selectedDateKey),
                          key: const ValueKey('nutrition_selected_date_text'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (isDevMode)
                          Text(
                            l10n.nutritionDevMockBadge,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('nutrition_today_button'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: relative.isToday
                          ? colorScheme.primary.withValues(alpha: 0.12)
                          : colorScheme.secondary.withValues(alpha: 0.12),
                      foregroundColor: relative.isToday
                          ? colorScheme.primary
                          : colorScheme.secondary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: controller.selectReferenceToday,
                    child: Text(
                      relative.isToday
                          ? relative.label
                          : '${relative.label} • ${l10n.nutritionDateToday}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: relative.isToday
                            ? colorScheme.primary
                            : colorScheme.secondary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('nutrition_next_day_button'),
                    tooltip: l10n.nutritionDateNextTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.selectNextDay,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),

        // Logging Status & Calibration Integrity Card (Compact)
        _NutritionLoggingStatusCard(
          summary: summary,
          controller: controller,
          l10n: l10n,
          tokens: tokens,
          colorScheme: colorScheme,
          theme: theme,
          isDevMode: isDevMode,
          languageCode: languageCode,
        ),
        const SizedBox(height: 10),

        // 1. Daily Meal Overview & Macronutrient Dashboard (Horizontal, Zero-Cramp Layout)
        PremiumSectionCard(
          leadingIcon: Icons.restaurant_menu_rounded,
          title: l10n.nutritionOverviewTitle,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tokens?.mutedSurface ??
                  colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${summary.categoriesWithEntriesCount}/4',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact full-width 3-button quick actions row (prevents title squishing)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('nutrition_quick_calorie_button'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () => _openFoodSearchSheet(
                        context,
                        initialQuickCalorieMode: true,
                      ),
                      icon: const Icon(
                        Icons.local_fire_department_outlined,
                        size: 15,
                      ),
                      label: Text(
                        languageCode == 'tr' ? 'Hızlı' : 'Quick',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('nutrition_barcode_button'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () => BarcodeScannerSheet.show(context),
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 15,
                      ),
                      label: Text(
                        languageCode == 'tr' ? 'Barkod' : 'Barcode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('nutrition_open_search_button'),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () => _openFoodSearchSheet(context),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 15,
                      ),
                      label: Text(
                        l10n.nutritionLogFoodAction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Calorie intake vs Optional Target
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens?.mutedSurface ??
                      colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _MetricStatColumn(
                          label: l10n.nutritionCalorieConsumedLabel,
                          value:
                              '${totals.caloriesKcal.toStringAsFixed(1)} kcal',
                          valueKey: const ValueKey(
                            'nutrition_daily_calories_value',
                          ),
                          valueColor: colorScheme.primary,
                        ),
                        if (calorieTarget != null) ...[
                          _MetricStatColumn(
                            label: l10n.nutritionCalorieTargetLabel,
                            value: '${calorieTarget.toStringAsFixed(0)} kcal',
                            valueKey: const ValueKey(
                              'nutrition_daily_target_value',
                            ),
                          ),
                          if (remainingCalories != null)
                            _MetricStatColumn(
                              label: remainingCalories >= 0
                                  ? l10n.nutritionCalorieRemainingLabel
                                  : l10n.nutritionCalorieOverTargetLabel,
                              value:
                                  '${remainingCalories.abs().toStringAsFixed(1)} kcal',
                              valueKey: const ValueKey(
                                'nutrition_daily_remaining_value',
                              ),
                              valueColor: remainingCalories >= 0
                                  ? colorScheme.secondary
                                  : colorScheme.tertiary,
                            ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (calorieTarget == null)
                      Text(
                        l10n.nutritionNoTargetSetNote,
                        key: const ValueKey('nutrition_no_target_note'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (isDevMode) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey(
                            'nutrition_toggle_sample_target_button',
                          ),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: controller.toggleDevSampleTarget,
                          icon: Icon(
                            calorieTarget == null
                                ? Icons.flag_outlined
                                : Icons.clear_rounded,
                            size: 16,
                          ),
                          label: Text(
                            calorieTarget == null
                                ? l10n.nutritionToggleSampleTargetAction
                                : l10n.nutritionClearSampleTargetAction,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Macronutrient Pills (Protein, Carbs, Fat)
              Row(
                children: [
                  Expanded(
                    child: _MacroSummaryTile(
                      tileKey: const ValueKey('nutrition_macro_protein_tile'),
                      label: l10n.homeMacroProtein,
                      grams: totals.proteinGrams,
                      targetGrams: proteinTarget,
                      accentColor: tokens?.macroProtein ?? colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MacroSummaryTile(
                      tileKey: const ValueKey('nutrition_macro_carbs_tile'),
                      label: l10n.homeMacroCarbs,
                      grams: totals.carbsGrams,
                      targetGrams: carbsTarget,
                      accentColor: tokens?.macroCarbs ?? colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MacroSummaryTile(
                      tileKey: const ValueKey('nutrition_macro_fat_tile'),
                      label: l10n.homeMacroFat,
                      grams: totals.fatGrams,
                      targetGrams: fatTarget,
                      accentColor: tokens?.macroFat ?? colorScheme.tertiary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1B. Quick Routines Strip (Copy Yesterday + Saved Meal Templates)
        Builder(
          builder: (context) {
            final isTr = languageCode == 'tr';
            final templates = ref.watch(mealTemplatesProvider);
            return Container(
              key: const ValueKey('nutrition_quick_routines_strip'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tokens?.cardSurface ?? colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      key: const ValueKey('nutrition_copy_yesterday_chip'),
                      avatar: Icon(
                        Icons.copy_all_rounded,
                        size: 15,
                        color: colorScheme.primary,
                      ),
                      label: Text(
                        isTr ? 'Dünü Kopyala' : 'Copy Yesterday',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () async {
                        final copied = await controller.copyYesterdayMeals();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              copied > 0
                                  ? (isTr
                                      ? 'Dünden $copied besin kopyalandı.'
                                      : 'Copied $copied items from yesterday.')
                                  : (isTr
                                      ? 'Düne ait kayıtlı besin bulunamadı.'
                                      : 'No meals found for yesterday.'),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    if (summary.categoriesWithEntriesCount > 0) ...[
                      ActionChip(
                        key: const ValueKey('nutrition_save_template_chip'),
                        avatar: Icon(
                          Icons.bookmark_add_outlined,
                          size: 15,
                          color: colorScheme.secondary,
                        ),
                        label: Text(
                          isTr ? 'Şablon Kaydet' : 'Save Template',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () async {
                          final nameCtrl = TextEditingController(
                            text: isTr ? 'Günlük Rutinim' : 'My Routine',
                          );
                          final chosen = await showDialog<String>(
                            context: context,
                            builder: (dCtx) => AlertDialog(
                              title: Text(
                                isTr ? 'Öğün Şablonu Kaydet' : 'Save Meal Template',
                              ),
                              content: TextField(
                                controller: nameCtrl,
                                autofocus: true,
                                decoration: InputDecoration(
                                  labelText: isTr ? 'Şablon Adı' : 'Template Name',
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dCtx).pop(),
                                  child: Text(isTr ? 'Vazgeç' : 'Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dCtx).pop(nameCtrl.text.trim()),
                                  child: Text(isTr ? 'Kaydet' : 'Save'),
                                ),
                              ],
                            ),
                          );
                          if (chosen != null && chosen.isNotEmpty) {
                            await ref
                                .read(mealTemplatesProvider.notifier)
                                .saveFromSummary(name: chosen, summary: summary);
                          }
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    for (final tpl in templates) ...[
                      InputChip(
                        key: ValueKey('nutrition_template_${tpl.id}'),
                        avatar: const Icon(Icons.bolt_rounded, size: 15),
                        label: Text(
                          '${tpl.name} (${tpl.totalCalories.toStringAsFixed(0)} kcal)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () async {
                          for (final item in tpl.items) {
                            await controller.addFoodToMeal(
                              food: item.food,
                              portionGrams: item.portionGrams,
                              category: item.category,
                            );
                          }
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isTr
                                    ? '${tpl.name} eklendi.'
                                    : 'Applied ${tpl.name}.',
                              ),
                            ),
                          );
                        },
                        onDeleted: () => ref
                            .read(mealTemplatesProvider.notifier)
                            .deleteTemplate(tpl.id),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 2. Water Intake Circular Ring Card
        Builder(
          builder: (context) {
            final isTr = languageCode == 'tr';
            final hydrationSettings = ref.watch(hydrationSettingsProvider);
            final analyticsState = ref.watch(analyticsControllerProvider);
            final onboardingState = ref.watch(onboardingControllerProvider);
            final latestWeightKg =
                analyticsState.weightHistory.measurements.isNotEmpty
                    ? analyticsState.weightHistory.measurements.last.weightKg
                    : onboardingState
                        .completedRecord?.bodyMeasurements.currentWeightKg;
            final hydrationAccent =
                tokens?.hydrationAccent ?? colorScheme.primary;
            final waterTargetMl = hydrationSettings.resolveEffectiveTargetMl(
              weightKg: latestWeightKg,
            );
            final waterProgress = waterTargetMl > 0
                ? (summary.waterIntakeMl / waterTargetMl).clamp(0.0, 1.0)
                : 0.0;
            final streak =
                hydrationSettings.currentStreakDays(state.selectedDateKey);

            return PremiumSectionCard(
              leadingIcon: Icons.water_drop_rounded,
              title: l10n.nutritionWaterSectionTitle,
              subtitle: streak > 0
                  ? (isTr ? '🔥 $streak gün seri' : '🔥 $streak day streak')
                  : l10n.nutritionWaterSectionSubtitle,
              trailing: TextButton.icon(
                key: const ValueKey('nutrition_water_customize_button'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => HydrationTrackerSheet.show(
                  context,
                  weightKg: latestWeightKg,
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(isTr ? 'Özelleştir' : 'Customize'),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CaloriRingGauge(
                        key: const ValueKey('nutrition_water_ring_gauge'),
                        progress: waterProgress,
                        color: hydrationAccent,
                        trackColor: tokens?.mutedSurface ??
                            colorScheme.surfaceContainerHighest,
                        size: 84,
                        strokeWidth: 8.5,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(waterProgress * 100).round()}%',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              '${(summary.waterIntakeMl / 1000).toStringAsFixed(1)}L',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: hydrationAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${summary.waterIntakeMl} ml',
                              key: const ValueKey(
                                'nutrition_water_intake_value',
                              ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: hydrationAccent,
                              ),
                            ),
                            Text(
                              isTr
                                  ? 'Hedef: $waterTargetMl ml'
                                  : 'Target: $waterTargetMl ml',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        key: const ValueKey('nutrition_water_add_250_button'),
                        onPressed: () async {
                          final newTotal = await controller.addWaterMl(
                            250,
                            targetMl: waterTargetMl,
                          );
                          if (newTotal != null) {
                            await ref
                                .read(hydrationSettingsProvider.notifier)
                                .recordIntakeEvent(
                                  dateKey: state.selectedDateKey,
                                  amountMl: 250,
                                  newTotalMl: newTotal,
                                  effectiveTargetMl: waterTargetMl,
                                  label: isTr ? 'Su Bardağı' : 'Water Glass',
                                );
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(l10n.nutritionWaterAdd250Action),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('nutrition_water_add_500_button'),
                        onPressed: () async {
                          final newTotal = await controller.addWaterMl(
                            500,
                            targetMl: waterTargetMl,
                          );
                          if (newTotal != null) {
                            await ref
                                .read(hydrationSettingsProvider.notifier)
                                .recordIntakeEvent(
                                  dateKey: state.selectedDateKey,
                                  amountMl: 500,
                                  newTotalMl: newTotal,
                                  effectiveTargetMl: waterTargetMl,
                                  label: isTr ? 'Küçük Şişe' : 'Small Bottle',
                                );
                          }
                        },
                        icon: const Icon(Icons.water_drop_rounded, size: 16),
                        label: const Text('+500 ml'),
                      ),
                      OutlinedButton(
                        key: const ValueKey('nutrition_water_reset_button'),
                        onPressed: () async {
                          await controller.resetWaterIntake();
                          await ref
                              .read(hydrationSettingsProvider.notifier)
                              .clearDateLogs(state.selectedDateKey);
                        },
                        child: Text(l10n.nutritionWaterResetAction),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 3. AI Food Photo Analysis Entry Card (Compact, no redundant subtitle)
        PremiumSectionCard(
          leadingIcon: Icons.camera_alt_outlined,
          title: l10n.nutritionAiPhotoCardTitle,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                key: const ValueKey('nutrition_ai_camera_button'),
                onPressed: () => _triggerAiPhotoAnalysis(
                  context,
                  ref,
                  sourceType: 'Camera',
                ),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(l10n.nutritionAiCameraAction),
              ),
              OutlinedButton.icon(
                key: const ValueKey('nutrition_ai_gallery_button'),
                onPressed: () => _triggerAiPhotoAnalysis(
                  context,
                  ref,
                  sourceType: 'Gallery',
                ),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(l10n.nutritionAiGalleryAction),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Four Meal Categories (Breakfast, Lunch, Dinner, Snacks)
        for (final meal in summary.orderedMeals) ...[
          PremiumSectionCard(
            key: ValueKey('meal_category_card_${meal.category.name}'),
            leadingIcon: _iconForCategory(meal.category),
            title: localizedMealCategoryName(l10n, meal.category),
            subtitle:
                '${meal.totals.caloriesKcal.toStringAsFixed(1)} kcal • '
                'P ${meal.totals.proteinGrams.toStringAsFixed(1)}g • '
                'C ${meal.totals.carbsGrams.toStringAsFixed(1)}g • '
                'F ${meal.totals.fatGrams.toStringAsFixed(1)}g',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (meal.category == MealCategory.snacks)
                  TextButton.icon(
                    key: const ValueKey('quick_calorie_snacks_button'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => _openFoodSearchSheet(
                      context,
                      initialCategory: MealCategory.snacks,
                      initialQuickCalorieMode: true,
                    ),
                    icon: const Icon(
                      Icons.local_fire_department_outlined,
                      size: 16,
                    ),
                    label: Text(
                      languageCode == 'tr' ? 'Hızlı kcal' : 'Quick kcal',
                    ),
                  ),
                IconButton(
                  key: ValueKey('add_food_to_${meal.category.name}_button'),
                  tooltip: l10n.nutritionLogFoodAction,
                  onPressed: () => _openFoodSearchSheet(
                    context,
                    initialCategory: meal.category,
                  ),
                  icon: Icon(
                    Icons.add_circle_outline_rounded,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
            child: meal.isEmpty
                ? Padding(
                    key: ValueKey('empty_meal_state_${meal.category.name}'),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      l10n.nutritionCategoryEmptyState,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (final item in meal.confirmedItems)
                        Container(
                          key: ValueKey('meal_item_tile_${item.id}'),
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
                                      item.food.localizedName(languageCode),
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.portionGrams.toStringAsFixed(0)} g • '
                                      '${item.calculatedNutrition.caloriesKcal.toStringAsFixed(1)} kcal • '
                                      'P ${item.calculatedNutrition.proteinGrams.toStringAsFixed(1)}g • '
                                      'C ${item.calculatedNutrition.carbsGrams.toStringAsFixed(1)}g • '
                                      'F ${item.calculatedNutrition.fatGrams.toStringAsFixed(1)}g',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: ValueKey('edit_meal_item_${item.id}'),
                                tooltip: l10n.nutritionEditItemTooltip,
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _openEditMealItemSheet(context, item),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                key: ValueKey('delete_meal_item_${item.id}'),
                                tooltip: l10n.nutritionDeleteItemTooltip,
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    controller.deleteMealItem(item.id),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
        ],

        // 5. Dışarıdan / Kayseri & Restoran Menüsü (Compact, no verbose subtitle)
        PremiumSectionCard(
          key: const ValueKey('nutrition_eating_out_section_card'),
          leadingIcon: Icons.storefront_rounded,
          title: languageCode == 'tr'
              ? 'Dışarıdan Yenenler'
              : 'Eating Out',
          trailing: IconButton(
            key: const ValueKey('open_eating_out_all_button'),
            tooltip: languageCode == 'tr' ? 'Tümünü Gör' : 'View All',
            onPressed: () => _openFoodSearchSheet(
              context,
              initialCategory: MealCategory.dinner,
              initialEatingOutMode: true,
            ),
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: colorScheme.primary,
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sub in <(String, String, String, IconData)>[
                ('out_doner', 'Döner', 'Doner', Icons.kebab_dining_rounded),
                ('out_pizza', 'Pizza', 'Pizza', Icons.local_pizza_outlined),
                ('out_burger', 'Burger', 'Burger', Icons.lunch_dining_outlined),
                ('out_kayseri', 'Kayseri & Pide', 'Kayseri & Pide', Icons.local_dining_rounded),
                ('out_tantuni', 'Tantuni & Çiğ Köfte', 'Tantuni', Icons.bakery_dining_outlined),
                ('out_sandwich', 'Tost & Kumru', 'Sandwich', Icons.breakfast_dining_outlined),
                ('out_dessert_cafe', 'Tatlı & Kahve', 'Dessert & Cafe', Icons.coffee_outlined),
              ])
                ActionChip(
                  key: ValueKey('nutrition_out_chip_${sub.$1}'),
                  avatar: Icon(sub.$4, size: 16, color: colorScheme.primary),
                  label: Text(languageCode == 'tr' ? sub.$2 : sub.$3),
                  onPressed: () => _openFoodSearchSheet(
                    context,
                    initialCategory: MealCategory.dinner,
                    initialEatingOutMode: true,
                    initialEatingOutSubFilter: sub.$1,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 6. Destekler / Supplementler (Compact, no verbose subtitle)
        PremiumSectionCard(
          key: const ValueKey('nutrition_supplements_section_card'),
          leadingIcon: Icons.bolt_rounded,
          title: languageCode == 'tr'
              ? 'Destekler & Supplementler'
              : 'Supplements',
          trailing: IconButton(
            key: const ValueKey('open_supplements_all_button'),
            tooltip: languageCode == 'tr' ? 'Tümünü Gör' : 'View All',
            onPressed: () => _openFoodSearchSheet(
              context,
              initialCategory: MealCategory.dinner,
              initialSupplementsMode: true,
            ),
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: colorScheme.primary,
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sub in <(String, String, String, IconData)>[
                ('sup_protein', 'Protein Tozu', 'Protein Powder', Icons.fitness_center_rounded),
                ('sup_performance', 'Kreatin & Performans', 'Creatine & Performance', Icons.flash_on_rounded),
                ('sup_vitamin', 'Vitamin & Mineral', 'Vitamins & Minerals', Icons.medication_outlined),
                ('sup_bar', 'Bar & İçecek', 'Bars & Shakes', Icons.local_drink_outlined),
              ])
                ActionChip(
                  key: ValueKey('nutrition_sup_chip_${sub.$1}'),
                  avatar: Icon(sub.$4, size: 16, color: colorScheme.primary),
                  label: Text(languageCode == 'tr' ? sub.$2 : sub.$3),
                  onPressed: () => _openFoodSearchSheet(
                    context,
                    initialCategory: MealCategory.dinner,
                    initialSupplementsMode: true,
                    initialSupplementSubFilter: sub.$1,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _MetricStatColumn extends StatelessWidget {
  const _MetricStatColumn({
    required this.label,
    required this.value,
    this.valueKey,
    this.valueColor,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          key: valueKey,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: valueColor ?? colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _MacroSummaryTile extends StatelessWidget {
  const _MacroSummaryTile({
    required this.tileKey,
    required this.label,
    required this.grams,
    required this.accentColor,
    this.targetGrams,
  });

  final Key tileKey;
  final String label;
  final double grams;
  final Color accentColor;
  final double? targetGrams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final valueText = targetGrams != null
        ? '${grams.toStringAsFixed(1)} / ${targetGrams!.toStringAsFixed(0)} g'
        : '${grams.toStringAsFixed(1)} g';

    return Container(
      key: tileKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            valueText,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionLoggingStatusCard extends StatelessWidget {
  const _NutritionLoggingStatusCard({
    required this.summary,
    required this.controller,
    required this.l10n,
    required this.tokens,
    required this.colorScheme,
    required this.theme,
    required this.isDevMode,
    required this.languageCode,
  });

  final DailyNutritionSummary summary;
  final NutritionController controller;
  final AppLocalizations l10n;
  final CaloriThemeTokens? tokens;
  final ColorScheme colorScheme;
  final ThemeData theme;
  final bool isDevMode;
  final String languageCode;

  Color _statusColor() {
    switch (summary.loggingStatus) {
      case 'completed':
        return Colors.green.shade700;
      case 'partial':
        return Colors.amber.shade800;
      case 'confirmed_zero':
        return Colors.indigo.shade600;
      case 'no_records':
      default:
        return colorScheme.outline;
    }
  }

  IconData _statusIcon() {
    switch (summary.loggingStatus) {
      case 'completed':
        return Icons.check_circle_rounded;
      case 'partial':
        return Icons.timelapse_rounded;
      case 'confirmed_zero':
        return Icons.nightlight_round;
      case 'no_records':
      default:
        return Icons.radio_button_unchecked_rounded;
    }
  }

  String _statusLabel() {
    switch (summary.loggingStatus) {
      case 'completed':
        return l10n.nutritionStatusBadgeCompleted;
      case 'partial':
        return l10n.nutritionStatusBadgePartial;
      case 'confirmed_zero':
        return l10n.nutritionStatusBadgeConfirmedZero;
      case 'no_records':
      default:
        return l10n.nutritionStatusBadgeNoRecords;
    }
  }

  String _statusExplanation() {
    switch (summary.loggingStatus) {
      case 'completed':
        return l10n.nutritionStatusExplanationCompleted;
      case 'partial':
        return l10n.nutritionStatusExplanationPartial;
      case 'confirmed_zero':
        return l10n.nutritionStatusExplanationConfirmedZero;
      case 'no_records':
      default:
        return l10n.nutritionStatusExplanationNoRecords;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor();

    return Container(
      key: const ValueKey('nutrition_logging_status_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_statusIcon(), color: statusColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.nutritionStatusCardTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                key: const ValueKey('nutrition_status_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _statusLabel(),
                  key: const ValueKey('nutrition_status_badge_text'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (isDevMode) ...[
            const SizedBox(height: 8),
            Text(
              _statusExplanation(),
              key: const ValueKey('nutrition_status_explanation_text'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (summary.isPartial)
                  FilledButton.icon(
                    key: const ValueKey('nutrition_complete_day_button'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final ok = await controller.completeDay();
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.nutritionEmptyDayCannotCompleteError),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(l10n.nutritionCompleteDayAction),
                  ),
                if (summary.isCompleted)
                  OutlinedButton.icon(
                    key: const ValueKey('nutrition_reopen_day_button'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => controller.reopenDay(),
                    icon: const Icon(Icons.lock_open_rounded, size: 16),
                    label: Text(l10n.nutritionReopenDayAction),
                  ),
                if (summary.isNoRecords)
                  OutlinedButton.icon(
                    key: const ValueKey('nutrition_confirm_zero_button'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final ok = await controller.confirmZeroIntake();
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.nutritionMealsExistCannotConfirmZeroError),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.nightlight_round, size: 16),
                    label: Text(l10n.nutritionConfirmZeroAction),
                  ),
                if (summary.isConfirmedZero)
                  OutlinedButton.icon(
                    key: const ValueKey('nutrition_revoke_zero_button'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => controller.clearFasting(),
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    label: Text(l10n.nutritionRevokeZeroAction),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
