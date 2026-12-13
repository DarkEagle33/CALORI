import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import '../activity/activity_screen.dart';
import '../activity/application/activity_controller.dart';
import '../analytics/application/analytics_controller.dart';
import '../auth/application/auth_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_chat_screen.dart';
import '../companion/presentation/kibo_companion_banner.dart';
import '../nutrition/application/nutrition_controller.dart';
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

      final summary = nutritionState.dailySummary;
      final totals = summary.dailyTotals;
      final calorieTarget = summary.optionalCalorieTargetKcal;
      final proteinTarget = summary.optionalProteinTargetGrams;

      final calorieSubtitle = calorieTarget != null
          ? '${totals.caloriesKcal.toStringAsFixed(0)} / ${calorieTarget.toStringAsFixed(0)} kcal'
          : '${totals.caloriesKcal.toStringAsFixed(0)} kcal • ${l10n.nutritionNoTargetSetNote}';
      final calorieProgress = (calorieTarget != null && calorieTarget > 0)
          ? (totals.caloriesKcal / calorieTarget).clamp(0.0, 1.0)
          : 0.0;

      final proteinValue = proteinTarget != null
          ? '${totals.proteinGrams.toStringAsFixed(0)} / ${proteinTarget.toStringAsFixed(0)}g'
          : '${totals.proteinGrams.toStringAsFixed(0)}g';
      final proteinProgress = (proteinTarget != null && proteinTarget > 0)
          ? (totals.proteinGrams / proteinTarget).clamp(0.0, 1.0)
          : 0.0;

      final carbsValue = '${totals.carbsGrams.toStringAsFixed(0)}g';
      final fatValue = '${totals.fatGrams.toStringAsFixed(0)}g';

      final waterLiters = summary.waterIntakeMl / 1000.0;
      final waterValue = '${waterLiters.toStringAsFixed(1)} L';
      final waterProgress = (waterLiters / 2.5).clamp(0.0, 1.0);

      final activityState = ref.watch(activityControllerProvider);
      final activityMinutes = activityState.totalDurationMinutes;
      final activityValue = activityMinutes > 0 ? '$activityMinutes min' : '0 steps';
      final activityProgress = (activityMinutes / 60.0).clamp(0.0, 1.0);

      final todayWorkout = workoutState.todaySummary;
      final workoutSubtitle = todayWorkout.totalSessions > 0
          ? l10n.workoutTodaySummaryCompleted(
              todayWorkout.totalCompletedSets,
              todayWorkout.totalVolumeKg.toStringAsFixed(1),
            )
          : l10n.workoutTodaySummaryNone;

      final latestWeightKg =
          analyticsState.weightHistory.measurements.isNotEmpty
              ? analyticsState.weightHistory.measurements.last.weightKg
              : onboardingState.completedRecord?.bodyMeasurements.currentWeightKg;
      final targetWeightKg = onboardingState
          .completedRecord?.fitnessGoalPreferences.targetWeightKg;
      final weightTrendSubtitle = latestWeightKg != null
          ? (targetWeightKg != null
              ? '${latestWeightKg.toStringAsFixed(1)} kg → ${targetWeightKg.toStringAsFixed(1)} kg'
              : '${latestWeightKg.toStringAsFixed(1)} kg')
          : l10n.analyticsWeightEmptyState;

      return ListView(
        key: const PageStorageKey<String>('shell_tab_home'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          KiboCompanionBanner(
            screenContext: KiboCompanionContext.home,
            onOpenAiAssistant: () => KiboChatScreen.open(context),
          ),
          const SizedBox(height: 12),

          // 1. Daily Calorie Summary (Real user state)
          PremiumSectionCard(
            leadingIcon: Icons.local_fire_department_outlined,
            title: l10n.homeDailyCalorieTitle,
            subtitle: calorieSubtitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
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
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Macronutrient Summary (Real user state)
          PremiumSectionCard(
            leadingIcon: Icons.pie_chart_outline_rounded,
            title: l10n.homeMacroSummaryTitle,
            child: Row(
              children: [
                Expanded(
                  child: _MacroPill(
                    label: l10n.homeMacroProtein,
                    value: proteinValue,
                    progress: proteinProgress,
                    color: tokens?.macroProtein ?? colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MacroPill(
                    label: l10n.homeMacroCarbs,
                    value: carbsValue,
                    progress: 0.0,
                    color: tokens?.macroCarbs ?? colorScheme.tertiary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MacroPill(
                    label: l10n.homeMacroFat,
                    value: fatValue,
                    progress: 0.0,
                    color: tokens?.macroFat ?? colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Water and Activity Cards (Real user state)
          Row(
            children: [
              Expanded(
                child: CompactMetricCard(
                  icon: Icons.water_drop_outlined,
                  label: l10n.homeWaterCardTitle,
                  value: waterValue,
                  accentColor: tokens?.hydrationAccent ?? colorScheme.primary,
                  progress: waterProgress,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CompactMetricCard(
                  icon: Icons.directions_walk_rounded,
                  label: l10n.homeActivityCardTitle,
                  value: activityValue,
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
