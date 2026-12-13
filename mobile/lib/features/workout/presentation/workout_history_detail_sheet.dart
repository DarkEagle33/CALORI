import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_controller.dart';
import '../domain/workout_models.dart';

/// Modal bottom sheet displaying completed workout session details,
/// exercises, completed sets, duration, and cross-session exercise performance comparison.
class WorkoutHistoryDetailSheet extends ConsumerWidget {
  const WorkoutHistoryDetailSheet({
    super.key,
    required this.session,
  });

  final WorkoutSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final controller = ref.read(workoutControllerProvider.notifier);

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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.workoutDetailSheetTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${session.dateKey} • ${session.localizedTitle(languageCode)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Summary metrics bar
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tokens?.mutedSurface ??
                      colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.workoutMetricDuration}: ${session.durationMinutes} min • '
                      '${l10n.workoutMetricCompletedSets}: ${session.totalCompletedSets} • '
                      '${l10n.workoutMetricTotalVolume}: ${session.totalVolumeKg.toStringAsFixed(1)} kg',
                      key: const ValueKey('workout_detail_summary_metrics'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (session.notes != null && session.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        session.notes!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              for (final workoutExercise in session.exercises) ...[
                Builder(
                  builder: (context) {
                    final historyEntries = controller.historyForExercise(
                      workoutExercise.exercise.id,
                    );
                    return Container(
                      key: ValueKey(
                        'detail_workout_exercise_${workoutExercise.id}',
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens?.cardSurface ?? colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: tokens?.borderOutline ??
                              colorScheme.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            workoutExercise.exercise.localizedName(
                              languageCode,
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final setItem in workoutExercise.sets)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '${l10n.workoutSetHeader} ${setItem.setNumber}: '
                                '${setItem.weightKg.toStringAsFixed(1)} kg × ${setItem.reps}'
                                '${setItem.rpe != null ? ' • RPE ${setItem.rpe!.toStringAsFixed(1)}' : ''}'
                                ' • ${setItem.volumeKg.toStringAsFixed(1)} kg',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (historyEntries.length > 1) ...[
                            const Divider(height: 16),
                            Text(
                              l10n.workoutComparePerformanceTitle,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            for (final entry in historyEntries)
                              Text(
                                '${entry.dateKey}: '
                                'Max ${entry.maxWeightKg.toStringAsFixed(1)} kg • '
                                '${entry.completedSetsCount} sets • '
                                'Vol ${entry.totalVolumeKg.toStringAsFixed(1)} kg',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
