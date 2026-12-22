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
import 'application/workout_controller.dart';
import 'application/workout_program_controller.dart';
import 'domain/workout_models.dart';
import 'domain/workout_program_models.dart';
import 'presentation/custom_program_builder_sheet.dart';
import 'presentation/exercise_catalog_sheet.dart';
import 'presentation/muscle_recovery_card.dart';
import 'presentation/workout_history_detail_sheet.dart';
import 'presentation/workout_logger_sheet.dart';
import 'presentation/workout_tools_sheet.dart';

/// Complete Workout Dashboard, Exercise Catalog entry, Active Workout Logger,
/// Personal Records, and Date-Organized Workout History screen.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key});

  Future<void> _startOrResumeWorkout(
    BuildContext context,
    WidgetRef ref,
  ) async {
    ref.read(workoutControllerProvider.notifier).startOrResumeWorkoutSession();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const WorkoutLoggerSheet(),
    );
  }

  Future<void> _openExerciseCatalog(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ExerciseCatalogSheet(),
    );
  }

  Future<void> _openWorkoutDetails(
    BuildContext context,
    WorkoutSession session,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => WorkoutHistoryDetailSheet(session: session),
    );
  }

  Future<void> _startProgramWorkout(
    BuildContext context,
    WidgetRef ref,
    WorkoutProgram program,
    WorkoutProgramDay day,
  ) async {
    ref.read(workoutControllerProvider.notifier).startWorkoutFromProgramDay(
          program: program,
          day: day,
        );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const WorkoutLoggerSheet(),
    );
  }

  Future<void> _openWorkoutTools(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const WorkoutToolsSheet(),
    );
  }

  Future<void> _openCustomProgramBuilder(
    BuildContext context, {
    WorkoutProgram? existingProgram,
  }) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CustomProgramBuilderSheet(
        existingProgram: existingProgram,
      ),
    );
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

    final state = ref.watch(workoutControllerProvider);
    final controller = ref.read(workoutControllerProvider.notifier);
    final programsState = ref.watch(workoutProgramControllerProvider);
    final programsController =
        ref.read(workoutProgramControllerProvider.notifier);
    final activeProgram = programsState.activeProgram;
    final nextDay = programsState.nextProgramDay;
    final isTr = languageCode == 'tr';
    final weekly = state.weeklySummary;
    final today = state.todaySummary;
    final hasActiveSession = state.activeSession != null;

    final todaySubtitle = today.totalSessions > 0
        ? l10n.workoutTodaySummaryCompleted(
            today.totalCompletedSets,
            today.totalVolumeKg.toStringAsFixed(1),
          )
        : l10n.workoutTodaySummaryNone;

    return SingleChildScrollView(
      key: const PageStorageKey<String>('shell_tab_workout'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        const KiboCompanionBanner(
          screenContext: KiboCompanionContext.workout,
        ),
        const SizedBox(height: 14),

        if (isDevMode) ...[
          // Development Mock Data Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: tokens?.cardSurface ?? colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: tokens?.borderOutline ?? colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.science_outlined,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.workoutDevMockBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 1. Today's Workout Summary + Next Scheduled Program Hero Card
        PremiumSectionCard(
          leadingIcon: Icons.fitness_center_rounded,
          title: l10n.workoutSummaryTitle,
          subtitle: todaySubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Next scheduled program day banner
              Container(
                key: const ValueKey('workout_next_program_banner'),
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${activeProgram.localizedName(languageCode)} • ${nextDay.localizedName(languageCode)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '~${nextDay.estimatedMinutes} dk',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      nextDay.localizedFocus(languageCode),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isTr
                          ? '${nextDay.exercises.length} hareket • Progressive Overload takibi aktif'
                          : '${nextDay.exercises.length} exercises • Progressive Overload active',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (activeProgram.days.length > 1) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < activeProgram.days.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    activeProgram.days[i]
                                        .localizedName(languageCode),
                                  ),
                                  selected: programsState.nextDayIndex %
                                          activeProgram.days.length ==
                                      i,
                                  onSelected: (_) =>
                                      programsController.selectDayIndex(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('workout_start_program_day_button'),
                        onPressed: () => _startProgramWorkout(
                          context,
                          ref,
                          activeProgram,
                          nextDay,
                        ),
                        icon: const Icon(Icons.bolt_rounded, size: 19),
                        label: Text(
                          isTr
                              ? '${nextDay.localizedName(languageCode)} Antrenmanını Başlat'
                              : 'Start ${nextDay.localizedName(languageCode)} Workout',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('workout_start_or_resume_button'),
                    onPressed: () => _startOrResumeWorkout(context, ref),
                    icon: Icon(
                      hasActiveSession
                          ? Icons.play_circle_fill_rounded
                          : Icons.play_arrow_rounded,
                      size: 20,
                    ),
                    label: Text(
                      hasActiveSession
                          ? l10n.workoutContinueAction
                          : l10n.workoutStartAction,
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('workout_browse_catalog_button'),
                    onPressed: () => _openExerciseCatalog(context),
                    icon: const Icon(Icons.accessibility_new_rounded, size: 18),
                    label: Text(l10n.workoutBrowseCatalogAction),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1A. 72h Muscle Recovery Heatmap
        MuscleRecoveryHeatmapCard(
          completedSessions: state.completedSessions,
          activeSession: state.activeSession,
          languageCode: languageCode,
        ),
        const SizedBox(height: 12),

        // 1B. Training Programs & Templates (Compact, no verbose subtitle)
        PremiumSectionCard(
          key: const ValueKey('workout_programs_section_card'),
          leadingIcon: Icons.view_agenda_outlined,
          title: isTr ? 'Programlarım & Şablonlar' : 'Programs & Templates',
          trailing: TextButton.icon(
            key: const ValueKey('workout_create_custom_program_button'),
            onPressed: () => _openCustomProgramBuilder(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(isTr ? 'Oluştur' : 'Create'),
          ),
          child: SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: programsState.allPrograms.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final prog = programsState.allPrograms[index];
                final isSelected = prog.id == activeProgram.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => programsController.selectActiveProgram(prog.id),
                  child: Container(
                    width: 188,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.primaryContainer.withValues(alpha: 0.55)
                          : (tokens?.mutedSurface ??
                              colorScheme.surfaceContainerHighest),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? colorScheme.primary
                            : (tokens?.borderOutline ??
                                colorScheme.outlineVariant),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                prog.localizedName(languageCode),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? colorScheme.primary
                                      : colorScheme.onSurface,
                                ),
                              ),
                            ),
                            if (prog.isCustom) ...[
                              InkWell(
                                key: ValueKey('edit_custom_program_${prog.id}'),
                                onTap: () => _openCustomProgramBuilder(
                                  context,
                                  existingProgram: prog,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => programsController
                                    .deleteCustomProgram(prog.id),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                  color: colorScheme.error,
                                ),
                              ),
                            ] else if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${prog.daysPerWeek} ${isTr ? 'gün/hafta' : 'days/wk'} • ${prog.localizedLevel(languageCode)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Text(
                            prog.localizedDescription(languageCode),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 1C. Quick Training Tools (Muscle Map Guide + 1RM & Plate Calculator)
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('workout_tool_muscle_guide_card'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openExerciseCatalog(context),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens?.cardSurface ?? colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.accessibility_new_rounded,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isTr ? 'Egzersiz & Kas Haritası' : 'Exercise & Muscle Map',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isTr
                            ? '45+ hareket, anatomi & form'
                            : '45+ lifts, anatomy & form',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                key: const ValueKey('workout_tool_1rm_plates_card'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openWorkoutTools(context),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens?.cardSurface ?? colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.calculate_outlined,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isTr ? '1RM & Plaka Hesapla' : '1RM & Plate Calc',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isTr
                            ? 'Maks. ağırlık & bar plakaları'
                            : 'Max strength & bar plates',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Weekly Workout Activity Overview
        PremiumSectionCard(
          leadingIcon: Icons.bar_chart_rounded,
          title: l10n.workoutWeeklyOverviewTitle,
          subtitle: l10n.workoutWeeklyOverviewSubtitle,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_sessions'),
                label: l10n.workoutMetricSessions,
                value: '${weekly.totalSessions}',
              ),
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_duration'),
                label: l10n.workoutMetricDuration,
                value: '${weekly.totalDurationMinutes} min',
              ),
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_sets'),
                label: l10n.workoutMetricCompletedSets,
                value: '${weekly.totalCompletedSets}',
              ),
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_exercises'),
                label: l10n.workoutMetricExercises,
                value: '${weekly.uniqueExerciseCount}',
              ),
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_volume'),
                label: l10n.workoutMetricTotalVolume,
                value: '${weekly.totalVolumeKg.toStringAsFixed(1)} kg',
              ),
              _WorkoutStatChip(
                chipKey: const ValueKey('workout_stat_reps'),
                label: l10n.workoutMetricTotalReps,
                value: '${weekly.totalCompletedReps}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Personal Records (PRs)
        PremiumSectionCard(
          leadingIcon: Icons.emoji_events_outlined,
          title: l10n.workoutPersonalRecordsTitle,
          subtitle: l10n.workoutPersonalRecordsSubtitle,
          child: state.personalRecords.isEmpty
              ? Padding(
                  key: const ValueKey('workout_prs_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    l10n.workoutPersonalRecordsEmpty,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final pr in state.personalRecords.values)
                      Container(
                        key: ValueKey('workout_pr_tile_${pr.exerciseId}'),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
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
                                    pr.localizedExerciseName(languageCode),
                                    style:
                                        theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${l10n.workoutPrDirectBadge}: '
                                    '${pr.maxWeightKg.toStringAsFixed(1)} kg × ${pr.repsAtMaxWeight} '
                                    '(${pr.maxSetVolumeKg.toStringAsFixed(1)} kg vol) • '
                                    '${pr.achievedDateKey}',
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${l10n.workoutPrEstimated1RmLabel}: '
                                '${pr.estimatedOneRepMaxKg.toStringAsFixed(1)} kg',
                                style: theme.textTheme.labelSmall?.copyWith(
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

        // 4. Recent Workout History (Date-Organized)
        PremiumSectionCard(
          leadingIcon: Icons.history_rounded,
          title: l10n.workoutHistorySectionTitle,
          subtitle: l10n.workoutHistorySectionSubtitle,
          trailing: isDevMode
              ? TextButton(
                  key: const ValueKey('workout_toggle_sample_history_button'),
                  onPressed: controller.toggleSampleHistory,
                  child: Text(
                    state.completedSessions.isEmpty
                        ? l10n.workoutToggleSampleHistoryAction
                        : l10n.workoutClearSampleHistoryAction,
                  ),
                )
              : null,
          child: state.completedSessions.isEmpty
              ? Padding(
                  key: const ValueKey('workout_history_empty_state'),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.workoutHistoryEmptyState,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final session in state.completedSessions)
                      Padding(
                        key: ValueKey('workout_history_tile_${session.id}'),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: tokens?.mutedSurface ??
                              colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onTap: () => _openWorkoutDetails(context, session),
                            title: Text(
                              '${session.dateKey} • ${session.localizedTitle(languageCode)}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${session.durationMinutes} min • '
                              '${session.exerciseCount} ${l10n.workoutMetricExercises.toLowerCase()} • '
                              '${session.totalCompletedSets} ${l10n.workoutMetricCompletedSets.toLowerCase()} • '
                              '${session.totalVolumeKg.toStringAsFixed(1)} kg',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
      ),
    );
  }
}

class _WorkoutStatChip extends StatelessWidget {
  const _WorkoutStatChip({
    required this.chipKey,
    required this.label,
    required this.value,
  });

  final Key chipKey;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      key: chipKey,
      width: 108,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.7) ??
            colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
