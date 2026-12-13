import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_controller.dart';
import '../domain/workout_calculator.dart';
import '../domain/workout_models.dart';
import 'exercise_catalog_sheet.dart';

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
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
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
    required String workoutExerciseId,
    WorkoutSet? existingSet,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _WorkoutSetEditorDialog(
        workoutExerciseId: workoutExerciseId,
        existingSet: existingSet,
      ),
    );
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
    if (finished && mounted) {
      Navigator.of(context).pop();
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
                    onPressed: controller.triggerRestBetweenSets,
                    icon: const Icon(Icons.self_improvement_rounded, size: 18),
                    label: Text(l10n.workoutRestBetweenSetsAction),
                  ),
                ],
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
                            const SizedBox(height: 6),
                            for (final setItem in workoutExercise.sets)
                              Container(
                                key: ValueKey('workout_set_row_${setItem.id}'),
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: setItem.isCompleted
                                      ? colorScheme.primaryContainer.withValues(
                                          alpha: 0.45,
                                        )
                                      : (tokens?.mutedSurface ??
                                            colorScheme.surfaceContainerHighest),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    IconButton(
                                      key: ValueKey(
                                        'toggle_complete_set_${setItem.id}',
                                      ),
                                      tooltip:
                                          l10n.workoutMarkSetCompletedTooltip,
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          controller.toggleSetCompletion(
                                            workoutExerciseId:
                                                workoutExercise.id,
                                            setId: setItem.id,
                                          ),
                                      icon: Icon(
                                        setItem.isCompleted
                                            ? Icons.check_circle_rounded
                                            : Icons.radio_button_unchecked_rounded,
                                        color: setItem.isCompleted
                                            ? colorScheme.primary
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${l10n.workoutSetHeader} ${setItem.setNumber}: '
                                        '${setItem.weightKg.toStringAsFixed(1)} kg × ${setItem.reps}'
                                        '${setItem.rpe != null ? ' • RPE ${setItem.rpe!.toStringAsFixed(1)}' : ''}'
                                        '${setItem.isCompleted ? ' • ${setItem.volumeKg.toStringAsFixed(1)} kg vol' : ''}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontWeight: setItem.isCompleted
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    IconButton(
                                      key: ValueKey('edit_set_${setItem.id}'),
                                      tooltip: l10n.workoutEditSetAction,
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _openSetEditorDialog(
                                        context,
                                        workoutExerciseId: workoutExercise.id,
                                        existingSet: setItem,
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    IconButton(
                                      key: ValueKey('delete_set_${setItem.id}'),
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
                              ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: ValueKey(
                                  'add_set_to_${workoutExercise.id}',
                                ),
                                onPressed: () => _openSetEditorDialog(
                                  context,
                                  workoutExerciseId: workoutExercise.id,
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
    required this.workoutExerciseId,
    this.existingSet,
  });

  final String workoutExerciseId;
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
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final s = widget.existingSet;
    _weightController = TextEditingController(
      text: (s?.weightKg ?? 30.0).toStringAsFixed(0),
    );
    _repsController = TextEditingController(
      text: (s?.reps ?? 10).toString(),
    );
    _rpeController = TextEditingController(
      text: s?.rpe != null ? s!.rpe!.toStringAsFixed(1) : '8.0',
    );
    _notesController = TextEditingController(text: s?.notes ?? '');
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _rpeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit(AppLocalizations l10n) {
    final weight = double.tryParse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final reps = int.tryParse(_repsController.text.trim());
    final rpeText = _rpeController.text.trim().replaceAll(',', '.');
    final rpe = rpeText.isEmpty ? null : double.tryParse(rpeText);

    if (!WorkoutCalculator.isValidWeightKg(weight) ||
        !WorkoutCalculator.isValidReps(reps) ||
        (rpeText.isNotEmpty && !WorkoutCalculator.isValidRpe(rpe))) {
      setState(() {
        _errorText = l10n.workoutErrorInvalidSetValues;
      });
      return;
    }

    final controller = ref.read(workoutControllerProvider.notifier);
    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    final bool ok;
    if (widget.existingSet == null) {
      ok = controller.addSetToExercise(
        workoutExerciseId: widget.workoutExerciseId,
        weightKg: weight!,
        reps: reps!,
        rpe: rpe,
        notes: notes,
      );
    } else {
      ok = controller.updateSetInExercise(
        workoutExerciseId: widget.workoutExerciseId,
        setId: widget.existingSet!.id,
        weightKg: weight!,
        reps: reps!,
        rpe: rpe,
        notes: notes,
      );
    }

    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return AlertDialog(
      title: Text(
        widget.existingSet == null
            ? l10n.workoutAddSetAction
            : l10n.workoutEditSetAction,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('set_editor_weight_input'),
              controller: _weightController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.workoutWeightKgLabel,
                isDense: true,
              ),
            ),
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
