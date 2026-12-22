import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_controller.dart';
import '../application/workout_program_controller.dart';
import '../domain/workout_calculator.dart';
import '../domain/workout_models.dart';
import '../domain/workout_program_models.dart';
import 'exercise_catalog_sheet.dart';
import 'exercise_detail_sheet.dart';

/// Modal bottom sheet for logging an active workout session:
/// adding/removing/reordering exercises, adding/editing/completing/deleting sets,
/// recording weight (kg), reps, RPE, notes, resting between sets, and finishing or discarding.
class WorkoutLoggerSheet extends ConsumerStatefulWidget {
  const WorkoutLoggerSheet({super.key});

  @override
  ConsumerState<WorkoutLoggerSheet> createState() => _WorkoutLoggerSheetState();
}

class _WorkoutLoggerSheetState extends ConsumerState<WorkoutLoggerSheet> {
  late final TextEditingController _durationController;
  late final TextEditingController _notesController;

  // Interactive Rest Timer state
  Timer? _restTimer;
  int _restTotalSeconds = 90;
  int _restRemainingSeconds = 0;
  bool _isRestRunning = false;

  @override
  void initState() {
    super.initState();
    final active = ref.read(workoutControllerProvider).activeSession;
    _durationController = TextEditingController(
      text: (active?.durationMinutes ?? 45).toString(),
    );
    _notesController = TextEditingController(text: active?.notes ?? '');
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _startRestTimer([int? seconds]) {
    _restTimer?.cancel();
    final duration = seconds ?? _restTotalSeconds;
    setState(() {
      _restTotalSeconds = duration;
      _restRemainingSeconds = duration;
      _isRestRunning = true;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_restRemainingSeconds <= 1) {
        timer.cancel();
        HapticFeedback.heavyImpact();
        setState(() {
          _restRemainingSeconds = 0;
          _isRestRunning = false;
        });
      } else {
        setState(() {
          _restRemainingSeconds -= 1;
        });
      }
    });
  }

  void _adjustRestSeconds(int delta) {
    setState(() {
      _restRemainingSeconds = (_restRemainingSeconds + delta).clamp(0, 600);
      if (_restRemainingSeconds > _restTotalSeconds) {
        _restTotalSeconds = _restRemainingSeconds;
      }
      if (_restRemainingSeconds == 0) {
        _restTimer?.cancel();
        _isRestRunning = false;
      }
    });
  }

  void _skipRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restRemainingSeconds = 0;
      _isRestRunning = false;
    });
  }

  String _formatSeconds(int total) {
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _openAddExercisePicker(BuildContext context) async {
    final controller = ref.read(workoutControllerProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ExerciseCatalogSheet(
        onExerciseSelected: controller.addExerciseToActiveSession,
      ),
    );
  }

  Future<void> _openSetEditorDialog(
    BuildContext context, {
    required WorkoutExercise workoutExercise,
    WorkoutSet? existingSet,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _WorkoutSetEditorDialog(
        workoutExercise: workoutExercise,
        existingSet: existingSet,
      ),
    );
  }

  String _formatBarbellPlates(double totalWeightKg, {double barKg = 20.0}) {
    if (totalWeightKg <= barKg) return '';
    var perSide = (totalWeightKg - barKg) / 2.0;
    const plates = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
    final chosen = <String>[];
    for (final p in plates) {
      while (perSide + 0.001 >= p) {
        chosen.add(p % 1 == 0 ? p.toInt().toString() : p.toString());
        perSide -= p;
      }
    }
    if (chosen.isEmpty) return '';
    return '${barKg.toInt()} bar + 2×(${chosen.join('+')})';
  }

  String _setTypeBadgeLabel(WorkoutSetType type, bool isTr) {
    return switch (type) {
      WorkoutSetType.warmup => 'W',
      WorkoutSetType.normal => '',
      WorkoutSetType.dropSet => 'D',
      WorkoutSetType.failure => 'F',
    };
  }

  String _formatSetSummary({
    required AppLocalizations l10n,
    required WorkoutExercise workoutExercise,
    required WorkoutSet setItem,
    required bool isTr,
  }) {
    final mode = workoutExercise.exercise.resolvedTrackingMode;
    final badge = _setTypeBadgeLabel(setItem.setType, isTr);
    final prefix = badge.isNotEmpty
        ? '[$badge] ${l10n.workoutSetHeader} ${setItem.setNumber}: '
        : '${l10n.workoutSetHeader} ${setItem.setNumber}: ';

    if (mode == ExerciseTrackingMode.cardio) {
      final mins = ((setItem.durationSeconds ?? 1800) / 60).round();
      final parts = <String>[
        '$mins ${isTr ? 'dk' : 'min'}',
        if (setItem.distanceKm != null && setItem.distanceKm! > 0)
          '${setItem.distanceKm!.toStringAsFixed(1)} km',
        if (setItem.inclinePercent != null && setItem.inclinePercent! > 0)
          '%${setItem.inclinePercent!.toStringAsFixed(0)} ${isTr ? 'eğim' : 'incl'}',
        if (setItem.speedKmh != null && setItem.speedKmh! > 0)
          '${setItem.speedKmh!.toStringAsFixed(1)} km/s',
        if (setItem.estimatedCaloriesKcal != null &&
            setItem.estimatedCaloriesKcal! > 0)
          '~${setItem.estimatedCaloriesKcal!.toStringAsFixed(0)} kcal',
      ];
      return '$prefix${parts.join(' • ')}';
    }

    if (mode == ExerciseTrackingMode.timedIsometric) {
      final secs = setItem.durationSeconds ?? 45;
      final extraWeight = setItem.weightKg > 0
          ? ' • +${setItem.weightKg.toStringAsFixed(1)} kg'
          : '';
      return '$prefix$secs ${isTr ? 'sn' : 's'}$extraWeight';
    }

    final isPerHand = setItem.weightEntryMode == WeightEntryMode.perHand;
    final weightLabel = setItem.isAssisted && setItem.weightKg > 0
        ? '-${setItem.weightKg.toStringAsFixed(1)} kg (${isTr ? 'Yardım' : 'Assist'})'
        : (isPerHand
            ? '${setItem.weightKg.toStringAsFixed(1)} kg/${isTr ? 'el' : 'hand'}'
            : '${setItem.weightKg.toStringAsFixed(1)} kg');

    final perHandTotalHint = isPerHand && setItem.weightKg > 0
        ? ' (${isTr ? 'Toplam' : 'Total'}: ${(setItem.weightKg * 2).toStringAsFixed(1)} kg)'
        : '';

    return '$prefix$weightLabel × ${setItem.reps}$perHandTotalHint'
        '${setItem.rpe != null ? ' • RPE ${setItem.rpe!.toStringAsFixed(1)}' : ''}'
        '${setItem.isCompleted ? ' • ${setItem.volumeKg.toStringAsFixed(1)} kg vol' : ''}';
  }

  Future<void> _finishSession() async {
    final parsedDuration =
        int.tryParse(_durationController.text.trim()) ?? 45;
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();
    final finished = await ref
        .read(workoutControllerProvider.notifier)
        .finishActiveWorkout(
          durationMinutesOverride: parsedDuration,
          notesOverride: notes,
        );
    if (finished) {
      await ref
          .read(workoutProgramControllerProvider.notifier)
          .advanceToNextDay();
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final state = ref.watch(workoutControllerProvider);
    final controller = ref.read(workoutControllerProvider.notifier);
    final session = state.activeSession;

    if (session == null) {
      return const SizedBox.shrink();
    }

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
                          l10n.workoutActiveLoggerSheetTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          session.localizedTitle(languageCode),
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
              const SizedBox(height: 8),

              // Incomplete sets notice
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens?.mutedSurface ??
                      colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.workoutIncompleteSetsNotice,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Duration & Notes inputs
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('workout_duration_input'),
                      controller: _durationController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.workoutDurationMinutesLabel,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonalIcon(
                    key: const ValueKey('workout_rest_between_sets_button'),
                    onPressed: () {
                      controller.triggerRestBetweenSets();
                      _startRestTimer();
                    },
                    icon: const Icon(Icons.timer_outlined, size: 18),
                    label: Text(l10n.workoutRestBetweenSetsAction),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Live Rest Timer Card (Auto-starts when a set is completed)
              Container(
                key: const ValueKey('workout_live_rest_timer_card'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _isRestRunning
                      ? colorScheme.primaryContainer.withValues(alpha: 0.65)
                      : (tokens?.mutedSurface ??
                          colorScheme.surfaceContainerHighest),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isRestRunning
                        ? colorScheme.primary.withValues(alpha: 0.4)
                        : (tokens?.borderOutline ?? colorScheme.outlineVariant),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.hourglass_bottom_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          languageCode == 'tr'
                              ? 'Dinlenme Sayacı'
                              : 'Rest Timer',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _isRestRunning
                              ? _formatSeconds(_restRemainingSeconds)
                              : _formatSeconds(_restTotalSeconds),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_isRestRunning)
                      Row(
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _adjustRestSeconds(-15),
                            child: const Text('-15s'),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _adjustRestSeconds(15),
                            child: const Text('+15s'),
                          ),
                          const Spacer(),
                          FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: _skipRestTimer,
                            child: Text(languageCode == 'tr' ? 'Atla' : 'Skip'),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final preset in [60, 90, 120, 180])
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text('${preset}s'),
                              selected: _restTotalSeconds == preset,
                              onSelected: (_) => _startRestTimer(preset),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('workout_session_notes_input'),
                controller: _notesController,
                decoration: InputDecoration(
                  hintText: l10n.workoutSessionNotesHint,
                  prefixIcon: const Icon(Icons.notes_rounded),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),

              // Add Exercise Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('workout_add_exercise_button'),
                  onPressed: () => _openAddExercisePicker(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.workoutAddExerciseButton),
                ),
              ),
              const SizedBox(height: 12),

              if (session.exercises.isEmpty)
                Padding(
                  key: const ValueKey('workout_empty_session_exercises'),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    l10n.workoutNoExercisesInSession,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                for (var exIndex = 0;
                    exIndex < session.exercises.length;
                    exIndex++) ...[
                  Builder(
                    builder: (context) {
                      final workoutExercise = session.exercises[exIndex];
                      final overloadAdvice = ProgressiveOverloadAdvisor.evaluate(
                        exercise: workoutExercise.exercise,
                        completedSessions: state.completedSessions,
                      );
                      final overloadColor = switch (overloadAdvice.type) {
                        OverloadRecommendationType.increaseWeight =>
                          const Color(0xFF257A63),
                        OverloadRecommendationType.addReps =>
                          colorScheme.primary,
                        OverloadRecommendationType.baseline =>
                          colorScheme.onSurfaceVariant,
                      };
                      return Container(
                        key: ValueKey(
                          'active_workout_exercise_${workoutExercise.id}',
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
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    workoutExercise.exercise.localizedName(
                                      languageCode,
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: languageCode == 'tr'
                                      ? 'Kas Haritası & Form'
                                      : 'Muscle Map & Form',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      useSafeArea: true,
                                      builder: (_) => ExerciseDetailSheet(
                                        exercise: workoutExercise.exercise,
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.accessibility_new_rounded,
                                    size: 19,
                                    color: colorScheme.primary,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey(
                                    'move_up_exercise_${workoutExercise.id}',
                                  ),
                                  tooltip: l10n.workoutMoveUpTooltip,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: exIndex > 0
                                      ? () =>
                                            controller
                                                .moveExerciseInActiveSession(
                                              workoutExerciseId:
                                                  workoutExercise.id,
                                              direction: -1,
                                            )
                                      : null,
                                  icon: const Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey(
                                    'move_down_exercise_${workoutExercise.id}',
                                  ),
                                  tooltip: l10n.workoutMoveDownTooltip,
                                  visualDensity: VisualDensity.compact,
                                  onPressed:
                                      exIndex < session.exercises.length - 1
                                      ? () =>
                                            controller
                                                .moveExerciseInActiveSession(
                                              workoutExerciseId:
                                                  workoutExercise.id,
                                              direction: 1,
                                            )
                                      : null,
                                  icon: const Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 18,
                                  ),
                                ),
                                if (exIndex < session.exercises.length - 1)
                                  IconButton(
                                    key: ValueKey(
                                      'superset_exercise_${workoutExercise.id}',
                                    ),
                                    tooltip: workoutExercise.isSuperset
                                        ? (languageCode == 'tr'
                                            ? 'Süper Seti Ayır'
                                            : 'Unlink Superset')
                                        : (languageCode == 'tr'
                                            ? 'Alttakiyle Süper Set Yap'
                                            : 'Pair as Superset'),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => controller
                                        .toggleSupersetWithNext(
                                          workoutExercise.id,
                                        ),
                                    icon: Icon(
                                      workoutExercise.isSuperset
                                          ? Icons.link_off_rounded
                                          : Icons.bolt_rounded,
                                      size: 18,
                                      color: workoutExercise.isSuperset
                                          ? colorScheme.primary
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                IconButton(
                                  key: ValueKey(
                                    'remove_exercise_${workoutExercise.id}',
                                  ),
                                  tooltip: l10n.workoutRemoveExerciseTooltip,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => controller
                                      .removeExerciseFromActiveSession(
                                        workoutExercise.id,
                                      ),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                            if (workoutExercise.isSuperset)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primary
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    languageCode == 'tr'
                                        ? '⚡ SÜPER SET — 1 set işaretlenince eşleşen hareket de tamamlanır'
                                        : '⚡ SUPERSET — Completing 1 set marks paired exercise together',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 6),
                            // Per-Exercise Rest Timer + Dumbbell Per-Hand / Total Toggle
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 14,
                                    color: colorScheme.primary,
                                  ),
                                  for (final sec in [45, 60, 90, 120, 180])
                                    ChoiceChip(
                                      visualDensity: const VisualDensity(
                                        horizontal: -3,
                                        vertical: -3,
                                      ),
                                      label: Text(
                                        '${sec}s',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      selected:
                                          workoutExercise.effectiveRestSeconds ==
                                              sec,
                                      onSelected: (_) =>
                                          controller.setExerciseRestSeconds(
                                        workoutExerciseId: workoutExercise.id,
                                        restSeconds: sec,
                                      ),
                                    ),
                                  if (workoutExercise
                                          .exercise.resolvedTrackingMode ==
                                      ExerciseTrackingMode.dumbbellPerHand)
                                    ActionChip(
                                      visualDensity: const VisualDensity(
                                        horizontal: -3,
                                        vertical: -3,
                                      ),
                                      avatar: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        workoutExercise
                                                    .effectiveWeightEntryMode ==
                                                WeightEntryMode.perHand
                                            ? (languageCode == 'tr'
                                                ? 'Tek El (kg/el)'
                                                : 'Per Hand')
                                            : (languageCode == 'tr'
                                                ? 'Toplam (2×)'
                                                : 'Total (2×)'),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      onPressed: () {
                                        final nextMode = workoutExercise
                                                    .effectiveWeightEntryMode ==
                                                WeightEntryMode.perHand
                                            ? WeightEntryMode.total
                                            : WeightEntryMode.perHand;
                                        controller.setExerciseWeightEntryMode(
                                          workoutExerciseId: workoutExercise.id,
                                          mode: nextMode,
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                            // Progressive Overload Coaching Banner
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: overloadColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: overloadColor.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    overloadAdvice.type ==
                                            OverloadRecommendationType
                                                .increaseWeight
                                        ? Icons.trending_up_rounded
                                        : Icons.bolt_rounded,
                                    size: 16,
                                    color: overloadColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      overloadAdvice
                                          .localizedMessage(languageCode),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: overloadColor,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var setIdx = 0;
                                setIdx < workoutExercise.sets.length;
                                setIdx++)
                              Builder(
                                builder: (context) {
                                  final setItem = workoutExercise.sets[setIdx];
                                  final prevSet = setIdx <
                                          overloadAdvice.previousSets.length
                                      ? overloadAdvice.previousSets[setIdx]
                                      : null;
                                  return Container(
                                    key: ValueKey(
                                      'workout_set_row_${setItem.id}',
                                    ),
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: setItem.isCompleted
                                          ? colorScheme.primaryContainer
                                              .withValues(alpha: 0.45)
                                          : (tokens?.mutedSurface ??
                                              colorScheme
                                                  .surfaceContainerHighest),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        IconButton(
                                          key: ValueKey(
                                            'toggle_complete_set_${setItem.id}',
                                          ),
                                          tooltip: l10n
                                              .workoutMarkSetCompletedTooltip,
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            final wasCompleted =
                                                setItem.isCompleted;
                                            controller.toggleSetCompletion(
                                              workoutExerciseId:
                                                  workoutExercise.id,
                                              setId: setItem.id,
                                            );
                                            if (!wasCompleted) {
                                              _startRestTimer(
                                                workoutExercise
                                                    .effectiveRestSeconds,
                                              );
                                            }
                                          },
                                          icon: Icon(
                                            setItem.isCompleted
                                                ? Icons.check_circle_rounded
                                                : Icons
                                                    .radio_button_unchecked_rounded,
                                            color: setItem.isCompleted
                                                ? colorScheme.primary
                                                : colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _formatSetSummary(
                                                  l10n: l10n,
                                                  workoutExercise:
                                                      workoutExercise,
                                                  setItem: setItem,
                                                  isTr: languageCode == 'tr',
                                                ),
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight:
                                                      setItem.isCompleted
                                                          ? FontWeight.w800
                                                          : FontWeight.w600,
                                                ),
                                              ),
                                              if (workoutExercise.exercise
                                                          .resolvedTrackingMode ==
                                                      ExerciseTrackingMode
                                                          .barbellTotal &&
                                                  setItem.weightKg > 20) ...[
                                                Builder(
                                                  builder: (_) {
                                                    final breakdown =
                                                        _formatBarbellPlates(
                                                      setItem.weightKg,
                                                    );
                                                    if (breakdown.isEmpty) {
                                                      return const SizedBox
                                                          .shrink();
                                                    }
                                                    return Text(
                                                      '🏋️ $breakdown',
                                                      style: theme.textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                        color: colorScheme
                                                            .primary,
                                                        fontSize: 10.5,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                              if (prevSet != null)
                                                Text(
                                                  '${languageCode == 'tr' ? 'Önceki' : 'Prev'}: '
                                                  '${prevSet.weightKg.toStringAsFixed(1)} kg × ${prevSet.reps}',
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          key: ValueKey(
                                            'edit_set_${setItem.id}',
                                          ),
                                          tooltip: l10n.workoutEditSetAction,
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => _openSetEditorDialog(
                                            context,
                                            workoutExercise: workoutExercise,
                                            existingSet: setItem,
                                          ),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                          ),
                                        ),
                                        IconButton(
                                          key: ValueKey(
                                            'delete_set_${setItem.id}',
                                          ),
                                          tooltip: l10n.workoutDeleteSetTooltip,
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () =>
                                              controller.deleteSetFromExercise(
                                            workoutExerciseId:
                                                workoutExercise.id,
                                            setId: setItem.id,
                                          ),
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: colorScheme.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: ValueKey(
                                  'add_set_to_${workoutExercise.id}',
                                ),
                                onPressed: () => _openSetEditorDialog(
                                  context,
                                  workoutExercise: workoutExercise,
                                ),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: Text(l10n.workoutAddSetAction),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],

              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('workout_discard_session_button'),
                      onPressed: () {
                        controller.discardActiveWorkout();
                        Navigator.of(context).pop();
                      },
                      child: Text(l10n.workoutDiscardSessionAction),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const ValueKey('workout_finish_session_button'),
                      onPressed: _finishSession,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(l10n.workoutFinishSessionAction),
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

class _WorkoutSetEditorDialog extends ConsumerStatefulWidget {
  const _WorkoutSetEditorDialog({
    required this.workoutExercise,
    this.existingSet,
  });

  final WorkoutExercise workoutExercise;
  final WorkoutSet? existingSet;

  @override
  ConsumerState<_WorkoutSetEditorDialog> createState() =>
      _WorkoutSetEditorDialogState();
}

class _WorkoutSetEditorDialogState
    extends ConsumerState<_WorkoutSetEditorDialog> {
  late final TextEditingController _weightController;
  late final TextEditingController _repsController;
  late final TextEditingController _rpeController;
  late final TextEditingController _notesController;
  late final TextEditingController _durationController;
  late final TextEditingController _distanceController;
  late final TextEditingController _inclineController;
  late final TextEditingController _speedController;
  late final TextEditingController _caloriesController;
  late WorkoutSetType _setType;
  late WeightEntryMode _weightEntryMode;
  late bool _isAssisted;
  double _barPresetKg = 20.0;
  String? _errorText;

  ExerciseTrackingMode get _mode =>
      widget.workoutExercise.exercise.resolvedTrackingMode;

  @override
  void initState() {
    super.initState();
    final s = widget.existingSet;
    _setType = s?.setType ?? WorkoutSetType.normal;
    _weightEntryMode =
        s?.weightEntryMode ?? widget.workoutExercise.effectiveWeightEntryMode;
    _isAssisted = s?.isAssisted ?? false;

    final defaultWeight = s?.weightKg ??
        (_mode == ExerciseTrackingMode.bodyweight ||
                _mode == ExerciseTrackingMode.timedIsometric ||
                _mode == ExerciseTrackingMode.cardio
            ? 0.0
            : (_mode == ExerciseTrackingMode.dumbbellPerHand ? 12.0 : 30.0));
    _weightController = TextEditingController(
      text: defaultWeight.toStringAsFixed(defaultWeight % 1 == 0 ? 0 : 1),
    );
    _repsController = TextEditingController(
      text: (s?.reps ?? (_mode == ExerciseTrackingMode.cardio ? 1 : 10))
          .toString(),
    );
    _rpeController = TextEditingController(
      text: s?.rpe != null
          ? s!.rpe!.toStringAsFixed(1)
          : (_mode == ExerciseTrackingMode.cardio ? '' : '8.0'),
    );
    _notesController = TextEditingController(text: s?.notes ?? '');
    _durationController = TextEditingController(
      text: _mode == ExerciseTrackingMode.cardio
          ? (((s?.durationSeconds ?? 1800) / 60).round()).toString()
          : (s?.durationSeconds ?? 45).toString(),
    );
    _distanceController = TextEditingController(
      text: s?.distanceKm != null ? s!.distanceKm!.toStringAsFixed(1) : '',
    );
    _inclineController = TextEditingController(
      text: s?.inclinePercent != null
          ? s!.inclinePercent!.toStringAsFixed(0)
          : '',
    );
    _speedController = TextEditingController(
      text: s?.speedKmh != null ? s!.speedKmh!.toStringAsFixed(1) : '',
    );
    _caloriesController = TextEditingController(
      text: s?.estimatedCaloriesKcal != null
          ? s!.estimatedCaloriesKcal!.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _rpeController.dispose();
    _notesController.dispose();
    _durationController.dispose();
    _distanceController.dispose();
    _inclineController.dispose();
    _speedController.dispose();
    _caloriesController.dispose();
    super.dispose();
  }

  void _submit(AppLocalizations l10n) {
    final isCardio = _mode == ExerciseTrackingMode.cardio;
    final isTimed = _mode == ExerciseTrackingMode.timedIsometric;

    final weight = isCardio
        ? 0.0
        : double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    final reps = isCardio || isTimed
        ? 1
        : int.tryParse(_repsController.text.trim());
    final rpeText = _rpeController.text.trim().replaceAll(',', '.');
    final rpe = rpeText.isEmpty ? null : double.tryParse(rpeText);

    int? durationSeconds;
    if (isCardio) {
      final mins = int.tryParse(_durationController.text.trim());
      if (mins == null || mins <= 0 || mins > 600) {
        setState(() => _errorText = l10n.workoutErrorInvalidSetValues);
        return;
      }
      durationSeconds = mins * 60;
    } else if (isTimed) {
      final secs = int.tryParse(_durationController.text.trim());
      if (secs == null || secs <= 0 || secs > 3600) {
        setState(() => _errorText = l10n.workoutErrorInvalidSetValues);
        return;
      }
      durationSeconds = secs;
    }

    if (!WorkoutCalculator.isValidWeightKg(weight) ||
        !WorkoutCalculator.isValidReps(reps) ||
        (rpeText.isNotEmpty && !WorkoutCalculator.isValidRpe(rpe))) {
      setState(() {
        _errorText = l10n.workoutErrorInvalidSetValues;
      });
      return;
    }

    double? parseOpt(TextEditingController c) {
      final t = c.text.trim().replaceAll(',', '.');
      if (t.isEmpty) return null;
      return double.tryParse(t);
    }

    final controller = ref.read(workoutControllerProvider.notifier);
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    final bool ok;
    if (widget.existingSet == null) {
      ok = controller.addSetToExercise(
        workoutExerciseId: widget.workoutExercise.id,
        weightKg: weight!,
        reps: reps!,
        rpe: rpe,
        notes: notes,
        setType: _setType,
        weightEntryMode: _weightEntryMode,
        durationSeconds: durationSeconds,
        distanceKm: isCardio ? parseOpt(_distanceController) : null,
        inclinePercent: isCardio ? parseOpt(_inclineController) : null,
        speedKmh: isCardio ? parseOpt(_speedController) : null,
        estimatedCaloriesKcal: isCardio ? parseOpt(_caloriesController) : null,
        isAssisted: _isAssisted,
      );
    } else {
      ok = controller.updateSetInExercise(
        workoutExerciseId: widget.workoutExercise.id,
        setId: widget.existingSet!.id,
        weightKg: weight!,
        reps: reps!,
        rpe: rpe,
        notes: notes,
        setType: _setType,
        weightEntryMode: _weightEntryMode,
        durationSeconds: durationSeconds,
        distanceKm: isCardio ? parseOpt(_distanceController) : null,
        inclinePercent: isCardio ? parseOpt(_inclineController) : null,
        speedKmh: isCardio ? parseOpt(_speedController) : null,
        estimatedCaloriesKcal: isCardio ? parseOpt(_caloriesController) : null,
        isAssisted: _isAssisted,
      );
    }

    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    final isCardio = _mode == ExerciseTrackingMode.cardio;
    final isTimed = _mode == ExerciseTrackingMode.timedIsometric;
    final isDumbbell = _mode == ExerciseTrackingMode.dumbbellPerHand;
    final isBarbell = _mode == ExerciseTrackingMode.barbellTotal;
    final isBodyweight = _mode == ExerciseTrackingMode.bodyweight ||
        _mode == ExerciseTrackingMode.weightedBodyweight;
    final parsedWeight = double.tryParse(
          _weightController.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;

    return AlertDialog(
      title: Text(
        widget.existingSet == null
            ? l10n.workoutAddSetAction
            : l10n.workoutEditSetAction,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Set Type Selector (W / Normal / D / F)
            if (!isCardio) ...[
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final entry in [
                    (WorkoutSetType.warmup, isTr ? 'Isınma (W)' : 'Warmup (W)'),
                    (WorkoutSetType.normal, 'Normal'),
                    (WorkoutSetType.dropSet, 'Drop (D)'),
                    (WorkoutSetType.failure, isTr ? 'Tükeniş (F)' : 'Failure (F)'),
                  ])
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(entry.$2, style: const TextStyle(fontSize: 11)),
                      selected: _setType == entry.$1,
                      onSelected: (_) => setState(() => _setType = entry.$1),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            if (isCardio) ...[
              TextField(
                key: const ValueKey('set_editor_cardio_duration_input'),
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isTr ? 'Süre (dk)' : 'Duration (min)',
                  suffixText: isTr ? 'dk' : 'min',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _distanceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: isTr ? 'Mesafe (km)' : 'Distance (km)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _inclineController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: isTr ? 'Eğim (%)' : 'Incline (%)',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _speedController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: isTr ? 'Hız (km/s)' : 'Speed (km/h)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _caloriesController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isTr ? 'Tahmini kcal' : 'Est. kcal',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (isTimed) ...[
              TextField(
                key: const ValueKey('set_editor_timed_duration_input'),
                controller: _durationController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isTr ? 'Süre (saniye)' : 'Duration (seconds)',
                  suffixText: isTr ? 'sn' : 's',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('set_editor_weight_input'),
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: isTr
                      ? 'Ek Ağırlık (kg, opsiyonel)'
                      : 'Added Weight (kg, optional)',
                  isDense: true,
                ),
              ),
            ] else ...[
              if (isDumbbell) ...[
                SegmentedButton<WeightEntryMode>(
                  segments: [
                    ButtonSegment<WeightEntryMode>(
                      value: WeightEntryMode.perHand,
                      label: Text(isTr ? 'Tek El' : 'Per Hand'),
                    ),
                    ButtonSegment<WeightEntryMode>(
                      value: WeightEntryMode.total,
                      label: Text(isTr ? 'Toplam' : 'Total'),
                    ),
                  ],
                  selected: {_weightEntryMode},
                  onSelectionChanged: (sel) =>
                      setState(() => _weightEntryMode = sel.first),
                ),
                const SizedBox(height: 10),
              ],
              if (isBodyweight) ...[
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: false,
                      label: Text(isTr ? '+ Ek Ağırlık' : '+ Added'),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text(isTr ? '- Yardım' : '- Assisted'),
                    ),
                  ],
                  selected: {_isAssisted},
                  onSelectionChanged: (sel) =>
                      setState(() => _isAssisted = sel.first),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                key: const ValueKey('set_editor_weight_input'),
                controller: _weightController,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: isDumbbell &&
                          _weightEntryMode == WeightEntryMode.perHand
                      ? (isTr ? 'Ağırlık (kg / el)' : 'Weight (kg / hand)')
                      : l10n.workoutWeightKgLabel,
                  helperText: isDumbbell &&
                          _weightEntryMode == WeightEntryMode.perHand &&
                          parsedWeight > 0
                      ? (isTr
                          ? 'Toplam: ${(parsedWeight * 2).toStringAsFixed(1)} kg (2×)'
                          : 'Total: ${(parsedWeight * 2).toStringAsFixed(1)} kg (2×)')
                      : null,
                  isDense: true,
                ),
              ),
              if (isBarbell) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        isTr ? '20 kg Olimpik' : '20 kg Olympic',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _barPresetKg == 20.0,
                      onSelected: (_) => setState(() => _barPresetKg = 20.0),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text(
                        '10 kg EZ-Bar',
                        style: TextStyle(fontSize: 11),
                      ),
                      selected: _barPresetKg == 10.0,
                      onSelected: (_) => setState(() => _barPresetKg = 10.0),
                    ),
                    for (final delta in [2.5, 5.0, 10.0])
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '+${delta % 1 == 0 ? delta.toInt() : delta}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          final next = parsedWeight + delta;
                          setState(() {
                            _weightController.text = next.toStringAsFixed(
                              next % 1 == 0 ? 0 : 1,
                            );
                          });
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('set_editor_reps_input'),
                controller: _repsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.workoutRepsLabel,
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('set_editor_rpe_input'),
                controller: _rpeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l10n.workoutRpeLabel,
                  isDense: true,
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('set_editor_notes_input'),
              controller: _notesController,
              decoration: InputDecoration(
                labelText: l10n.workoutSetNotesHint,
                isDense: true,
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                key: const ValueKey('set_editor_error_text'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          key: const ValueKey('set_editor_save_button'),
          onPressed: () => _submit(l10n),
          child: Text(l10n.nutritionSaveChangesAction),
        ),
      ],
    );
  }
}
