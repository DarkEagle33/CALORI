import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import '../auth/application/auth_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_companion_banner.dart';
import 'application/analytics_controller.dart';
import 'domain/analytics_models.dart';
import 'presentation/weight_entry_sheet.dart';

/// Unified Progress, Weight Trend, Nutrition/Workout Aggregation, and
/// Adaptive Energy Calibration & Recommendation Dashboard.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Future<void> _openWeightEntrySheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const WeightEntrySheet(),
    );
  }

  String _rangeLabel(AppLocalizations l10n, AnalyticsDateRange range) {
    switch (range) {
      case AnalyticsDateRange.daily:
        return l10n.analyticsRangeDaily;
      case AnalyticsDateRange.weekly:
        return l10n.analyticsRangeWeekly;
      case AnalyticsDateRange.monthly:
        return l10n.analyticsRangeMonthly;
    }
  }

  String _goalComparisonLabel(
    AppLocalizations l10n,
    WeightGoalComparison status,
  ) {
    switch (status) {
      case WeightGoalComparison.alignedWithGoal:
        return l10n.analyticsWeightGoalOnTrack;
      case WeightGoalComparison.stableVariance:
      case WeightGoalComparison.divergingFromGoal:
        return l10n.analyticsWeightGoalStable;
      case WeightGoalComparison.insufficientData:
        return l10n.analyticsWeightGoalNeedsData;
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

    final state = ref.watch(analyticsControllerProvider);
    final controller = ref.read(analyticsControllerProvider.notifier);
    final weightTrend = state.weightTrend;
    final nutrition = state.nutritionSummary;
    final workout = state.workoutSummary;
    final calibration = state.calibrationStatus;
    final recommendation = state.activeRecommendation;

    return ListView(
      key: const PageStorageKey<String>('shell_tab_analytics'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const KiboCompanionBanner(
          screenContext: KiboCompanionContext.analytics,
        ),
        const SizedBox(height: 12),

        // Date Range Selector & Dev Dataset Mode Toggle
        Container(
          key: const ValueKey('analytics_range_selector_card'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens?.cardSurface ?? colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: tokens?.borderOutline ?? colorScheme.outlineVariant,
            ),
            boxShadow: [
              BoxShadow(
                color: tokens?.softShadow ?? Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDevMode) ...[
                Row(
                  children: [
                    Icon(
                      Icons.analytics_outlined,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.analyticsDevMockBadge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final range in AnalyticsDateRange.values)
                    ChoiceChip(
                      key: ValueKey('analytics_range_${range.name}'),
                      label: Text(_rangeLabel(l10n, range)),
                      selected: state.selectedRange == range,
                      onSelected: (_) => controller.selectDateRange(range),
                    ),
                ],
              ),
              if (isDevMode) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  key: const ValueKey('analytics_toggle_dataset_mode_button'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: controller.toggleDatasetMode,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                  label: Text(l10n.analyticsToggleSampleDataAction),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1. Weight Trend & Body Weight Tracking
        PremiumSectionCard(
          leadingIcon: Icons.show_chart_rounded,
          title: l10n.analyticsWeightTitle,
          subtitle: l10n.analyticsWeightSubtitle,
          trailing: FilledButton.tonalIcon(
            key: const ValueKey('analytics_open_weight_sheet_button'),
            onPressed: () => _openWeightEntrySheet(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(l10n.analyticsLogWeightAction),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (weightTrend.measurementCount == 0)
                Padding(
                  key: const ValueKey('analytics_weight_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.analyticsWeightEmptyState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              else ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_weight_latest_value'),
                      label: l10n.analyticsWeightLatestLabel,
                      value:
                          '${weightTrend.latestWeightKg!.toStringAsFixed(1)} kg',
                    ),
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_weight_change_value'),
                      label: l10n.analyticsWeightChangePrevLabel,
                      value: weightTrend.changeFromPreviousKg != null
                          ? '${weightTrend.changeFromPreviousKg! >= 0 ? '+' : ''}${weightTrend.changeFromPreviousKg!.toStringAsFixed(1)} kg'
                          : '—',
                    ),
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey(
                        'analytics_weight_weekly_avg_value',
                      ),
                      label: l10n.analyticsWeightWeeklyAvgLabel,
                      value: weightTrend.weeklyAverageWeightKg != null
                          ? '${weightTrend.weeklyAverageWeightKg!.toStringAsFixed(1)} kg'
                          : '—',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (weightTrend.points.isNotEmpty) ...[
                  SizedBox(
                    key: const ValueKey('analytics_weight_line_chart'),
                    height: 160,
                    child: _WeightTrendChart(
                      points: weightTrend.points,
                      rawColor: colorScheme.primary,
                      smoothedColor: colorScheme.tertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (weightTrend.hasSufficientDataForTrend) ...[
                        _LegendDot(
                          color: colorScheme.tertiary,
                          label: l10n.analyticsWeightSmoothedLabel,
                        ),
                        const SizedBox(width: 14),
                      ],
                      _LegendDot(
                        color: colorScheme.primary,
                        label: l10n.analyticsWeightRawLabel,
                      ),
                    ],
                  ),
                ],
                if (!weightTrend.hasSufficientDataForTrend) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey('analytics_weight_insufficient_banner'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tokens?.mutedSurface ??
                          colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.analyticsWeightInsufficientTrend,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  '${l10n.analyticsWeightGoalProgressLabel}: '
                  '${_goalComparisonLabel(l10n, weightTrend.goalComparison)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.analyticsWeightFluctuationNote,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Adaptive Energy & Calibration Architecture
        PremiumSectionCard(
          leadingIcon: Icons.tune_rounded,
          title: l10n.analyticsEnergyCardTitle,
          subtitle: l10n.analyticsEnergyCardSubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.analyticsCalibrationProgressLabel(
                        calibration.observedDays,
                      ),
                      key: const ValueKey('analytics_calibration_status_text'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${(calibration.dataCompletenessRatio * 100).toStringAsFixed(0)}% logged',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (calibration.observedDays /
                        calibration.initialCalibrationDaysRequired)
                    .clamp(0.0, 1.0),
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.analyticsEnergyDisclaimer,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),

              if (state.energyCalculationStatus == 'age_not_eligible')
                Container(
                  key: const ValueKey('analytics_energy_age_ineligible_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Energy expenditure estimation is not available for users under 19 years old. Adult predictive models are not validated for pediatric populations.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else if (state.isBackendUnavailable)
                Container(
                  key: const ValueKey('analytics_energy_unavailable_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Energy calculation service is temporarily unavailable. Calorie targets remain unchanged.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else if (recommendation == null)
                Container(
                  key: const ValueKey('analytics_energy_insufficient_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.analyticsEnergyInsufficientState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Container(
                  key: const ValueKey('analytics_recommendation_card'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.analyticsRecommendationPendingTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _AnalyticsMetricBox(
                            boxKey: const ValueKey('rec_prev_target'),
                            label: l10n.analyticsRecommendationPreviousTarget,
                            value: recommendation.previousTargetKcal != null
                                ? '${recommendation.previousTargetKcal!.toStringAsFixed(0)} kcal'
                                : '—',
                          ),
                          _AnalyticsMetricBox(
                            boxKey: const ValueKey('rec_proposed_target'),
                            label: l10n.analyticsRecommendationProposedTarget,
                            value:
                                '${recommendation.proposedTargetKcal.toStringAsFixed(0)} kcal',
                          ),
                          _AnalyticsMetricBox(
                            boxKey: const ValueKey('rec_est_expenditure'),
                            label: l10n.analyticsRecommendationEstExpenditure,
                            value:
                                '~${recommendation.energyEstimate.estimatedExpenditureKcal.toStringAsFixed(0)} kcal',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${l10n.analyticsRecommendationConfidence}: ${recommendation.confidence.name.toUpperCase()} • '
                        '${l10n.analyticsRecommendationCompleteness}: ${(recommendation.dataCompletenessRatio * 100).toStringAsFixed(0)}% • '
                        '${l10n.analyticsRecommendationMethod}: ${recommendation.calculationMethodVersion}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        recommendation.localizedExplanation(languageCode),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      if (recommendation.status ==
                          RecommendationStatus.pendingUserApproval)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const ValueKey(
                                  'analytics_reject_recommendation_button',
                                ),
                                onPressed:
                                    controller.rejectActiveRecommendation,
                                child: Text(
                                  l10n.analyticsRejectRecommendationAction,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey(
                                  'analytics_approve_recommendation_button',
                                ),
                                onPressed:
                                    controller.approveActiveRecommendation,
                                child: Text(
                                  l10n.analyticsApproveRecommendationAction,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Container(
                          key: const ValueKey(
                            'analytics_recommendation_decision_badge',
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            recommendation.status ==
                                    RecommendationStatus.approvedByUser
                                ? l10n.analyticsRecommendationApprovedBadge
                                : l10n.analyticsRecommendationRejectedBadge,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Nutrition Consistency, Calorie Intake & Hydration
        PremiumSectionCard(
          leadingIcon: Icons.pie_chart_outline_rounded,
          title: l10n.analyticsNutritionTitle,
          subtitle: l10n.analyticsNutritionLoggedDaysValue(
            nutrition.loggedDaysCount,
            nutrition.totalDaysInRange,
          ),
          child: !nutrition.hasConfirmedLogs
              ? Padding(
                  key: const ValueKey('analytics_nutrition_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.analyticsNutritionEmptyState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        _AnalyticsMetricBox(
                          boxKey: const ValueKey('analytics_avg_calories_box'),
                          label: l10n.analyticsNutritionAvgCalories,
                          value:
                              '${nutrition.averageDailyCaloriesKcal!.toStringAsFixed(0)} kcal',
                        ),
                        if (nutrition.confirmedCalorieTargetKcal != null)
                          _AnalyticsMetricBox(
                            boxKey: const ValueKey(
                              'analytics_confirmed_target_box',
                            ),
                            label: l10n.nutritionCalorieTargetLabel,
                            value:
                                '${nutrition.confirmedCalorieTargetKcal!.toStringAsFixed(0)} kcal',
                          ),
                        _AnalyticsMetricBox(
                          boxKey: const ValueKey('analytics_avg_water_box'),
                          label: l10n.analyticsWaterTrendTitle,
                          value:
                              '${nutrition.averageWaterIntakeMl.toStringAsFixed(0)} ml',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      key: const ValueKey('analytics_macro_bar_chart'),
                      height: 110,
                      child: _MacroDistributionBarChart(
                        proteinGrams: nutrition.averageDailyProteinGrams ?? 0,
                        carbsGrams: nutrition.averageDailyCarbsGrams ?? 0,
                        fatGrams: nutrition.averageDailyFatGrams ?? 0,
                        proteinColor:
                            tokens?.macroProtein ?? colorScheme.primary,
                        carbsColor: tokens?.macroCarbs ?? colorScheme.secondary,
                        fatColor: tokens?.macroFat ?? colorScheme.tertiary,
                        proteinLabel: l10n.homeMacroProtein,
                        carbsLabel: l10n.homeMacroCarbs,
                        fatLabel: l10n.homeMacroFat,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // 4. Workout Activity & Exercise Strength Progression
        PremiumSectionCard(
          leadingIcon: Icons.bolt_rounded,
          title: l10n.analyticsActivityTitle,
          subtitle: l10n.analyticsActivitySubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!workout.hasCompletedWorkouts)
                Padding(
                  key: const ValueKey('analytics_workout_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.analyticsWorkoutEmptyState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              else ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_workout_sessions_box'),
                      label: l10n.analyticsWorkoutFrequencyLabel,
                      value: '${workout.completedSessionsCount}',
                    ),
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_workout_duration_box'),
                      label: l10n.workoutMetricDuration,
                      value: '${workout.totalDurationMinutes} min',
                    ),
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_workout_sets_box'),
                      label: l10n.workoutMetricCompletedSets,
                      value: '${workout.totalCompletedSets}',
                    ),
                    _AnalyticsMetricBox(
                      boxKey: const ValueKey('analytics_workout_volume_box'),
                      label: l10n.analyticsWorkoutTotalVolumeLabel,
                      value: '${workout.totalVolumeKg.toStringAsFixed(1)} kg',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.analyticsStrengthProgressTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final ex in state.availableExercises.take(4))
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: ValueKey('strength_ex_chip_${ex.id}'),
                            label: Text(ex.localizedName(languageCode)),
                            selected:
                                state.selectedStrengthExerciseId == ex.id,
                            onSelected: (_) =>
                                controller.selectStrengthExercise(ex.id),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in state.strengthProgressionEntries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${entry.dateKey}: Max ${entry.maxWeightKg.toStringAsFixed(1)} kg • '
                      '${entry.completedSetsCount} sets • '
                      'Vol ${entry.totalVolumeKg.toStringAsFixed(1)} kg',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AnalyticsMetricBox extends StatelessWidget {
  const _AnalyticsMetricBox({
    required this.boxKey,
    required this.label,
    required this.value,
  });

  final Key boxKey;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      key: boxKey,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.7) ??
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
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _WeightTrendChart extends StatelessWidget {
  const _WeightTrendChart({
    required this.points,
    required this.rawColor,
    required this.smoothedColor,
  });

  final List<WeightTrendPoint> points;
  final Color rawColor;
  final Color smoothedColor;

  @override
  Widget build(BuildContext context) {
    final rawSpots = <FlSpot>[];
    final smoothedSpots = <FlSpot>[];

    double minWeight = double.infinity;
    double maxWeight = double.negativeInfinity;

    for (var i = 0; i < points.length; i++) {
      final w = points[i].rawWeightKg;
      if (w < minWeight) minWeight = w;
      if (w > maxWeight) maxWeight = w;
      rawSpots.add(FlSpot(i.toDouble(), w));
      if (points[i].smoothedWeightKg != null) {
        smoothedSpots.add(FlSpot(i.toDouble(), points[i].smoothedWeightKg!));
      }
    }

    final minY = (minWeight - 1.5).floorToDouble();
    final maxY = (maxWeight + 1.5).ceilToDouble();

    return LineChart(
      LineChartData(
        minY: minY < 0 ? 0 : minY,
        maxY: maxY <= minY ? minY + 3 : maxY,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, _) => Text(
                value.toStringAsFixed(0),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: points.length > 5 ? (points.length / 4).ceilToDouble() : 1,
              getTitlesWidget: (value, _) {
                final idx = value.round();
                if (idx < 0 || idx >= points.length) {
                  return const SizedBox.shrink();
                }
                final parts = points[idx].dateKey.split('-');
                final label = parts.length == 3
                    ? '${parts[2]}/${parts[1]}'
                    : points[idx].dateKey;
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: rawSpots,
            isCurved: false,
            color: rawColor,
            barWidth: 2.5,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: rawColor.withValues(alpha: 0.12),
            ),
          ),
          if (smoothedSpots.isNotEmpty)
            LineChartBarData(
              spots: smoothedSpots,
              isCurved: true,
              color: smoothedColor,
              barWidth: 3,
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }
}

class _MacroDistributionBarChart extends StatelessWidget {
  const _MacroDistributionBarChart({
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.proteinColor,
    required this.carbsColor,
    required this.fatColor,
    required this.proteinLabel,
    required this.carbsLabel,
    required this.fatLabel,
  });

  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final Color proteinColor;
  final Color carbsColor;
  final Color fatColor;
  final String proteinLabel;
  final String carbsLabel;
  final String fatLabel;

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, _) {
                final text = switch (value.toInt()) {
                  0 => '$proteinLabel (${proteinGrams.toStringAsFixed(0)}g)',
                  1 => '$carbsLabel (${carbsGrams.toStringAsFixed(0)}g)',
                  2 => '$fatLabel (${fatGrams.toStringAsFixed(0)}g)',
                  _ => '',
                };
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          BarChartGroupData(
            x: 0,
            barRods: [
              BarChartRodData(
                toY: proteinGrams,
                color: proteinColor,
                width: 22,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
          BarChartGroupData(
            x: 1,
            barRods: [
              BarChartRodData(
                toY: carbsGrams,
                color: carbsColor,
                width: 22,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
          BarChartGroupData(
            x: 2,
            barRods: [
              BarChartRodData(
                toY: fatGrams,
                color: fatColor,
                width: 22,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
