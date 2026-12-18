import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import '../activity/activity_screen.dart';
import '../activity/application/activity_controller.dart';
import '../activity/application/health_sync_controller.dart';
import '../analytics/application/analytics_controller.dart';
import '../auth/application/auth_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_chat_screen.dart';
import '../companion/presentation/kibo_companion_banner.dart';
import '../nutrition/application/custom_daily_targets_controller.dart';
import '../nutrition/application/hydration_settings_controller.dart';
import '../nutrition/application/nutrition_controller.dart';
import '../nutrition/domain/nutrition_calculator.dart';
import '../nutrition/presentation/custom_daily_targets_sheet.dart';
import '../nutrition/presentation/hydration_tracker_sheet.dart';
import '../onboarding/application/onboarding_controller.dart';
import '../workout/application/workout_controller.dart';

/// Home destination screen containing all required Phase 2.3 foundation sections.
///
/// In Development Mode (`CALORI_DEVELOPMENT_MODE=true`), preserves the Phase 2.3
/// foundation preview values for localization and widget verification.
/// In Production Mode (`CALORI_DEVELOPMENT_MODE=false`), renders strictly real
/// user-scoped state (empty/zero state when no meals/workouts/steps are logged)
/// and never displays hardcoded mock numbers.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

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

    if (!isDevMode) {
      final nutritionState = ref.watch(nutritionControllerProvider);
      final workoutState = ref.watch(workoutControllerProvider);
      final onboardingState = ref.watch(onboardingControllerProvider);
      final analyticsState = ref.watch(analyticsControllerProvider);
      final languageCode = Localizations.localeOf(context).languageCode;
      final isTr = languageCode == 'tr';

      // Reset daily calorie and macro budgets automatically when a new calendar day starts.
      final realTodayKey = NutritionController.formatDateKey(
        NutritionController.currentLocalTodayUtc(),
      );
      if (nutritionState.selectedDateKey != realTodayKey) {
        Future.microtask(
          () => ref
              .read(nutritionControllerProvider.notifier)
              .syncToTodayIfDayChanged(),
        );
      }

      final summary = nutritionState.dailySummary;
      final totals = summary.dailyTotals;

      final latestWeightKg =
          analyticsState.weightHistory.measurements.isNotEmpty
              ? analyticsState.weightHistory.measurements.last.weightKg
              : onboardingState.completedRecord?.bodyMeasurements.currentWeightKg;

      final customTargetsState = ref.watch(customDailyTargetsProvider);
      final autoTargets = DailyNutritionTargetCalculator.calculateFromProfile(
        record: onboardingState.completedRecord,
        latestWeightKg: latestWeightKg,
        overrideCalorieTargetKcal: summary.optionalCalorieTargetKcal,
        overrideProteinTargetGrams: summary.optionalProteinTargetGrams,
      );
      final targets = customTargetsState.resolveEffectiveTargets(autoTargets);

      final String calorieSubtitle;
      final double calorieProgress;
      if (targets != null && targets.caloriesKcal > 0) {
        final remainingKcal = targets.caloriesKcal - totals.caloriesKcal;
        if (remainingKcal >= 0) {
          calorieSubtitle = isTr
              ? '${remainingKcal.toStringAsFixed(0)} kcal kaldı • Hedef: ${targets.caloriesKcal.toStringAsFixed(0)} kcal'
              : '${remainingKcal.toStringAsFixed(0)} kcal left • Target: ${targets.caloriesKcal.toStringAsFixed(0)} kcal';
        } else {
          calorieSubtitle = isTr
              ? '${remainingKcal.abs().toStringAsFixed(0)} kcal aşıldı • Hedef: ${targets.caloriesKcal.toStringAsFixed(0)} kcal'
              : '${remainingKcal.abs().toStringAsFixed(0)} kcal over • Target: ${targets.caloriesKcal.toStringAsFixed(0)} kcal';
        }
        calorieProgress =
            (remainingKcal / targets.caloriesKcal).clamp(0.0, 1.0);
      } else {
        calorieSubtitle =
            '${totals.caloriesKcal.toStringAsFixed(0)} kcal • ${l10n.nutritionNoTargetSetNote}';
        calorieProgress = 0.0;
      }

      String formatMacroRemaining(double? targetGrams, double consumedGrams) {
        if (targetGrams == null || targetGrams <= 0) {
          return '${consumedGrams.toStringAsFixed(0)}g';
        }
        final remaining = targetGrams - consumedGrams;
        if (remaining >= 0) {
          return isTr
              ? '${remaining.toStringAsFixed(0)}g kaldı'
              : '${remaining.toStringAsFixed(0)}g left';
        }
        return isTr
            ? '+${remaining.abs().toStringAsFixed(0)}g fazla'
            : '+${remaining.abs().toStringAsFixed(0)}g over';
      }

      double macroRemainingProgress(double? targetGrams, double consumedGrams) {
        if (targetGrams == null || targetGrams <= 0) {
          return 0.0;
        }
        return ((targetGrams - consumedGrams) / targetGrams).clamp(0.0, 1.0);
      }

      final proteinValue = formatMacroRemaining(
        targets?.proteinGrams,
        totals.proteinGrams,
      );
      final proteinProgress = macroRemainingProgress(
        targets?.proteinGrams,
        totals.proteinGrams,
      );

      final carbsValue = formatMacroRemaining(
        targets?.carbsGrams,
        totals.carbsGrams,
      );
      final carbsProgress = macroRemainingProgress(
        targets?.carbsGrams,
        totals.carbsGrams,
      );

      final fatValue = formatMacroRemaining(
        targets?.fatGrams,
        totals.fatGrams,
      );
      final fatProgress = macroRemainingProgress(
        targets?.fatGrams,
        totals.fatGrams,
      );

      final hydrationSettings = ref.watch(hydrationSettingsProvider);
      final activityState = ref.watch(activityControllerProvider);
      final healthSyncState = ref.watch(healthSyncProvider);
      final todayHealthSnapshot =
          healthSyncState.snapshotForDate(realTodayKey);
      final syncedSteps = todayHealthSnapshot?.steps ?? 0;
      final syncedKcal = todayHealthSnapshot?.caloriesKcal ?? 0.0;
      final syncedMinutes = todayHealthSnapshot?.estimatedWalkingMinutes ?? 0;

      final activityMinutes = activityState.totalDurationMinutes > 0
          ? activityState.totalDurationMinutes
          : syncedMinutes;
      final hasActiveMovement = activityMinutes > 0 ||
          syncedSteps > 0 ||
          workoutState.todaySummary.totalSessions > 0;
      final waterTargetMl = hydrationSettings.resolveEffectiveTargetMl(
        weightKg: latestWeightKg,
        hasActiveWorkoutOrActivity: hasActiveMovement,
      );
      final waterLiters = summary.waterIntakeMl / 1000.0;
      final waterTargetLiters = waterTargetMl / 1000.0;
      final waterValue = '${waterLiters.toStringAsFixed(1)} L';
      final waterProgress = waterTargetMl > 0
          ? (summary.waterIntakeMl / waterTargetMl).clamp(0.0, 1.0)
          : 0.0;
      final waterStreak =
          hydrationSettings.currentStreakDays(nutritionState.selectedDateKey);

      const activityTargetMinutes = 60;
      const dailyStepGoal = 10000;
      final hasSyncedHealthData = syncedSteps > 0 || syncedKcal > 0;
      final activityValue = hasSyncedHealthData
          ? (isTr ? '$syncedSteps adım' : '$syncedSteps steps')
          : (activityMinutes > 0
              ? (isTr ? '$activityMinutes dk' : '$activityMinutes min')
              : (isTr ? '0 dk' : '0 min'));
      final activitySubtitle = hasSyncedHealthData
          ? (isTr
              ? '${syncedKcal.round()} kcal • $activityMinutes dk'
              : '${syncedKcal.round()} kcal • $activityMinutes min')
          : (isTr
              ? '/ $activityTargetMinutes dk'
              : '/ $activityTargetMinutes min');
      final minuteProgress =
          (activityMinutes / activityTargetMinutes).clamp(0.0, 1.0);
      final stepProgress = (syncedSteps / dailyStepGoal).clamp(0.0, 1.0);
      final activityProgress = hasSyncedHealthData
          ? (stepProgress > minuteProgress ? stepProgress : minuteProgress)
          : minuteProgress;

      final todayWorkout = workoutState.todaySummary;
      final workoutSubtitle = todayWorkout.totalSessions > 0
          ? l10n.workoutTodaySummaryCompleted(
              todayWorkout.totalCompletedSets,
              todayWorkout.totalVolumeKg.toStringAsFixed(1),
            )
          : l10n.workoutTodaySummaryNone;

      final targetWeightKg = onboardingState
          .completedRecord?.fitnessGoalPreferences.targetWeightKg;
      final weightTrendSubtitle = latestWeightKg != null
          ? (targetWeightKg != null
              ? '${latestWeightKg.toStringAsFixed(1)} kg → ${targetWeightKg.toStringAsFixed(1)} kg'
              : '${latestWeightKg.toStringAsFixed(1)} kg')
          : l10n.analyticsWeightEmptyState;

      return ListView(
        key: const PageStorageKey<String>('shell_tab_home'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: [
          KiboCompanionBanner(
            screenContext: KiboCompanionContext.home,
            onOpenAiAssistant: () => KiboChatScreen.open(context),
          ),
          const SizedBox(height: 14),

          // 1. Hero Daily Calorie Ring Card (Remaining Countdown)
          PremiumSectionCard(
            leadingIcon: Icons.local_fire_department_rounded,
            title: l10n.homeDailyCalorieTitle,
            subtitle: targets == null ? calorieSubtitle : null,
            trailing: TextButton.icon(
              key: const ValueKey('home_edit_daily_targets_button'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () {
                showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => CustomDailyTargetsSheet(
                    autoCalculatedTargets: autoTargets,
                  ),
                );
              },
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: Text(
                customTargetsState.isActiveDayBoost
                    ? (isTr ? '+200 Spor' : '+200 Active')
                    : (customTargetsState.hasValidCustomValues
                        ? (isTr ? 'Özel' : 'Custom')
                        : (isTr ? 'Düzenle' : 'Edit')),
              ),
            ),
            child: targets != null && targets.caloriesKcal > 0
                ? Row(
                    children: [
                      CaloriRingGauge(
                        key: const ValueKey('home_calorie_ring_gauge'),
                        progress: calorieProgress,
                        color: (targets.caloriesKcal - totals.caloriesKcal) < 0
                            ? colorScheme.error
                            : colorScheme.primary,
                        trackColor: tokens?.mutedSurface ??
                            colorScheme.surfaceContainerHighest,
                        size: 124,
                        strokeWidth: 11,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (targets.caloriesKcal - totals.caloriesKcal)
                                  .abs()
                                  .toStringAsFixed(0),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: (targets.caloriesKcal -
                                            totals.caloriesKcal) <
                                        0
                                    ? colorScheme.error
                                    : colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              (targets.caloriesKcal - totals.caloriesKcal) >= 0
                                  ? (isTr ? 'kcal kaldı' : 'kcal left')
                                  : (isTr ? 'kcal aşıldı' : 'kcal over'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _HeroCalorieStatRow(
                              icon: Icons.flag_outlined,
                              label: isTr ? 'Günlük Hedef' : 'Daily Target',
                              value:
                                  '${targets.caloriesKcal.toStringAsFixed(0)} kcal',
                              accentColor: colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            _HeroCalorieStatRow(
                              icon: Icons.restaurant_rounded,
                              label: isTr ? 'Tüketilen' : 'Consumed',
                              value:
                                  '${totals.caloriesKcal.toStringAsFixed(0)} kcal',
                              accentColor:
                                  tokens?.macroCarbs ?? colorScheme.tertiary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: calorieProgress,
                      minHeight: 10,
                      backgroundColor: tokens?.mutedSurface ??
                          colorScheme.surfaceContainerHighest,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(colorScheme.primary),
                    ),
                  ),
          ),
          const SizedBox(height: 14),

          // 2. Macronutrient Ring Trio (Remaining Countdown)
          PremiumSectionCard(
            leadingIcon: Icons.pie_chart_outline_rounded,
            title: l10n.homeMacroSummaryTitle,
            child: Row(
              children: [
                Expanded(
                  child: _MacroRingTile(
                    label: l10n.homeMacroProtein,
                    remainingText: proteinValue,
                    targetText: targets != null
                        ? '${targets.proteinGrams.toStringAsFixed(0)}g'
                        : null,
                    progress: proteinProgress,
                    color: tokens?.macroProtein ?? colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MacroRingTile(
                    label: l10n.homeMacroCarbs,
                    remainingText: carbsValue,
                    targetText: targets != null
                        ? '${targets.carbsGrams.toStringAsFixed(0)}g'
                        : null,
                    progress: carbsProgress,
                    color: tokens?.macroCarbs ?? colorScheme.tertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MacroRingTile(
                    label: l10n.homeMacroFat,
                    remainingText: fatValue,
                    targetText: targets != null
                        ? '${targets.fatGrams.toStringAsFixed(0)}g'
                        : null,
                    progress: fatProgress,
                    color: tokens?.macroFat ?? colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Water and Activity Circular Ring Cards (matching Calorie & Macro rings)
          Row(
            children: [
              Expanded(
                child: _CircularMetricRingCard(
                  key: const ValueKey('home_water_ring_card'),
                  ringKey: const ValueKey('home_water_ring_gauge'),
                  icon: Icons.water_drop_rounded,
                  label: l10n.homeWaterCardTitle,
                  centerValue: waterValue,
                  targetSubtitle:
                      '/ ${waterTargetLiters.toStringAsFixed(1)} L${waterStreak > 0 ? ' • 🔥$waterStreak' : ''}',
                  accentColor: tokens?.hydrationAccent ?? colorScheme.primary,
                  progress: waterProgress,
                  onTap: () => HydrationTrackerSheet.show(
                    context,
                    weightKg: latestWeightKg,
                    hasActiveWorkoutOrActivity: hasActiveMovement,
                  ),
                  quickActionTooltip: '+250 ml',
                  onQuickAction: () async {
                    final newTotal = await ref
                        .read(nutritionControllerProvider.notifier)
                        .addWaterMl(250, targetMl: waterTargetMl);
                    if (newTotal != null) {
                      await ref
                          .read(hydrationSettingsProvider.notifier)
                          .recordIntakeEvent(
                            dateKey: nutritionState.selectedDateKey,
                            amountMl: 250,
                            newTotalMl: newTotal,
                            effectiveTargetMl: waterTargetMl,
                            label: isTr ? 'Su Bardağı' : 'Water Glass',
                          );
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CircularMetricRingCard(
                  key: const ValueKey('home_activity_ring_card'),
                  ringKey: const ValueKey('home_activity_ring_gauge'),
                  icon: Icons.directions_walk_rounded,
                  label: l10n.homeActivityCardTitle,
                  centerValue: activityValue,
                  targetSubtitle: activitySubtitle,
                  accentColor: colorScheme.primary,
                  progress: activityProgress,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ActivityScreen(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 4. Workout Summary (Real user state)
          PremiumSectionCard(
            leadingIcon: Icons.fitness_center_rounded,
            title: l10n.homeWorkoutSummaryTitle,
            subtitle: workoutSubtitle,
          ),
          const SizedBox(height: 12),

          // 5. Weight Trend Preview (Real user state)
          PremiumSectionCard(
            leadingIcon: Icons.monitor_weight_outlined,
            title: l10n.homeWeightTrendTitle,
            subtitle: weightTrendSubtitle,
          ),
          const SizedBox(height: 12),

          // 6. Adaptive Calorie System Preview
          PremiumSectionCard(
            leadingIcon: Icons.tune_rounded,
            title: l10n.homeAdaptiveCalorieTitle,
            subtitle: l10n.homeAdaptiveCalorieSubtitle,
          ),
          const SizedBox(height: 12),

          // 7. AI Assistant Entry Point
          PremiumSectionCard(
            leadingIcon: Icons.auto_awesome_rounded,
            title: l10n.aiAssistantTitle,
            subtitle: l10n.aiAssistantSubtitle,
            onTap: () => KiboChatScreen.open(context),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => KiboChatScreen.open(context),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(l10n.aiAssistantEntryAction),
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      key: const PageStorageKey<String>('shell_tab_home'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Foundation status header (also preserves existing localization test assertions)
        PremiumSectionCard(
          leadingIcon: Icons.eco_outlined,
          title: l10n.homePlaceholderTitle,
          subtitle: l10n.homePlaceholderSubtitle,
        ),
        const SizedBox(height: 12),

        // Kibo Companion persistent presence
        KiboCompanionBanner(
          screenContext: KiboCompanionContext.home,
          onOpenAiAssistant: () => KiboChatScreen.open(context),
        ),
        const SizedBox(height: 12),

        // 1. Daily Calorie Summary Placeholder
        PremiumSectionCard(
          leadingIcon: Icons.local_fire_department_outlined,
          title: l10n.homeDailyCalorieTitle,
          subtitle: l10n.homeDailyCalorieSubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: 1480 / 2150,
                  minHeight: 10,
                  backgroundColor:
                      tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Macronutrient Summary
        PremiumSectionCard(
          leadingIcon: Icons.pie_chart_outline_rounded,
          title: l10n.homeMacroSummaryTitle,
          child: Row(
            children: [
              Expanded(
                child: _MacroPill(
                  label: l10n.homeMacroProtein,
                  value: '118 / 155g',
                  progress: 118 / 155,
                  color: tokens?.macroProtein ?? colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroPill(
                  label: l10n.homeMacroCarbs,
                  value: '142 / 210g',
                  progress: 142 / 210,
                  color: tokens?.macroCarbs ?? colorScheme.tertiary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MacroPill(
                  label: l10n.homeMacroFat,
                  value: '46 / 65g',
                  progress: 46 / 65,
                  color: tokens?.macroFat ?? colorScheme.secondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Water and Activity Cards
        Row(
          children: [
            Expanded(
              child: CompactMetricCard(
                icon: Icons.water_drop_outlined,
                label: l10n.homeWaterCardTitle,
                value: l10n.homeWaterCardValue,
                accentColor: tokens?.hydrationAccent ?? colorScheme.primary,
                progress: 1.8 / 2.5,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CompactMetricCard(
                icon: Icons.directions_walk_rounded,
                label: l10n.homeActivityCardTitle,
                value: l10n.homeActivityCardValue,
                accentColor: colorScheme.primary,
                progress: 7840 / 10000,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ActivityScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4. Workout Summary
        PremiumSectionCard(
          leadingIcon: Icons.fitness_center_rounded,
          title: l10n.homeWorkoutSummaryTitle,
          subtitle: l10n.homeWorkoutSummarySubtitle,
        ),
        const SizedBox(height: 12),

        // 5. Weight Trend Preview
        PremiumSectionCard(
          leadingIcon: Icons.monitor_weight_outlined,
          title: l10n.homeWeightTrendTitle,
          subtitle: l10n.homeWeightTrendSubtitle,
        ),
        const SizedBox(height: 12),

        // 6. Adaptive Calorie System Preview
        PremiumSectionCard(
          leadingIcon: Icons.tune_rounded,
          title: l10n.homeAdaptiveCalorieTitle,
          subtitle: l10n.homeAdaptiveCalorieSubtitle,
        ),
        const SizedBox(height: 12),

        // 7. AI Assistant Entry Point
        PremiumSectionCard(
          leadingIcon: Icons.auto_awesome_rounded,
          title: l10n.aiAssistantTitle,
          subtitle: l10n.aiAssistantSubtitle,
          onTap: () => KiboChatScreen.open(context),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => KiboChatScreen.open(context),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: Text(l10n.aiAssistantEntryAction),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  final String label;
  final String value;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: colorScheme.surface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCalorieStatRow extends StatelessWidget {
  const _HeroCalorieStatRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: accentColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MacroRingTile extends StatelessWidget {
  const _MacroRingTile({
    required this.label,
    required this.remainingText,
    required this.progress,
    required this.color,
    this.targetText,
  });

  final String label;
  final String remainingText;
  final String? targetText;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.65) ??
            colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          CaloriRingGauge(
            progress: progress,
            color: color,
            trackColor: colorScheme.surface,
            size: 56,
            strokeWidth: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  remainingText.split(' ').first,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (targetText != null) ...[
            const SizedBox(height: 2),
            Text(
              '/ $targetText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CircularMetricRingCard extends StatelessWidget {
  const _CircularMetricRingCard({
    super.key,
    this.ringKey,
    required this.icon,
    required this.label,
    required this.centerValue,
    required this.targetSubtitle,
    required this.accentColor,
    required this.progress,
    required this.onTap,
    this.onQuickAction,
    this.quickActionTooltip,
  });

  final Key? ringKey;
  final IconData icon;
  final String label;
  final String centerValue;
  final String targetSubtitle;
  final Color accentColor;
  final double progress;
  final VoidCallback onTap;
  final VoidCallback? onQuickAction;
  final String? quickActionTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Material(
      color: tokens?.cardSurface ?? colorScheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: tokens?.borderOutline ?? colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: accentColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (onQuickAction != null)
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: IconButton.filledTonal(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        tooltip: quickActionTooltip,
                        onPressed: onQuickAction,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              CaloriRingGauge(
                key: ringKey,
                progress: progress,
                color: accentColor,
                trackColor: tokens?.mutedSurface ??
                    colorScheme.surfaceContainerHighest,
                size: 74,
                strokeWidth: 7.5,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      centerValue,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                targetSubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
