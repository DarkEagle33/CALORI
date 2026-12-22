import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_controller.dart';
import '../application/workout_program_controller.dart';
import '../domain/workout_models.dart';
import '../domain/workout_program_models.dart';
import 'exercise_catalog_sheet.dart';

/// Modal sheet enabling users to build or edit their own custom workout routine
/// (e.g. Mon / Wed / Fri split with custom exercises, smart tracking inputs,
/// per-exercise rest timers, supersets, and exercise reordering).
class CustomProgramBuilderSheet extends ConsumerStatefulWidget {
  const CustomProgramBuilderSheet({
    super.key,
    this.existingProgram,
  });

  /// When provided, opens in Edit mode and updates this custom program in-place.
  final WorkoutProgram? existingProgram;

  @override
  ConsumerState<CustomProgramBuilderSheet> createState() =>
      _CustomProgramBuilderSheetState();
}

class _EditableProgramDay {
  _EditableProgramDay({
    required this.id,
    required this.name,
    required this.exercises,
  });

  final String id;
  String name;
  List<WorkoutProgramExercise> exercises;
}

class _CustomProgramBuilderSheetState
    extends ConsumerState<CustomProgramBuilderSheet> {
  late final TextEditingController _nameController;
  late final List<_EditableProgramDay> _days;
  int _selectedDayIdx = 0;
  String? _errorText;

  bool get _isEditing => widget.existingProgram != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProgram;
    if (existing != null && existing.days.isNotEmpty) {
      _nameController = TextEditingController(text: existing.nameTr);
      _days = [
        for (final day in existing.days)
          _EditableProgramDay(
            id: day.id,
            name: day.nameTr,
            exercises: List<WorkoutProgramExercise>.from(day.exercises),
          ),
      ];
    } else {
      _nameController = TextEditingController();
      _days = [
        _EditableProgramDay(
          id: 'custom_day_1',
          name: 'Gün 1 (Pazartesi)',
          exercises: [],
        ),
        _EditableProgramDay(
          id: 'custom_day_2',
          name: 'Gün 2 (Çarşamba)',
          exercises: [],
        ),
        _EditableProgramDay(
          id: 'custom_day_3',
          name: 'Gün 3 (Cuma)',
          exercises: [],
        ),
      ];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<WorkoutProgramExercise?> _showExerciseConfigDialog({
    required Exercise exercise,
    required bool isTr,
    WorkoutProgramExercise? existing,
  }) async {
    final trackingMode = existing?.trackingMode ?? exercise.resolvedTrackingMode;
    final isCardio = trackingMode == ExerciseTrackingMode.cardio;
    final isTimed = trackingMode == ExerciseTrackingMode.timedIsometric;
    final isDumbbell = trackingMode == ExerciseTrackingMode.dumbbellPerHand;
    final isBarbell = trackingMode == ExerciseTrackingMode.barbellTotal;
    final isBodyweight = trackingMode == ExerciseTrackingMode.bodyweight ||
        trackingMode == ExerciseTrackingMode.weightedBodyweight;

    var entryMode = existing?.weightEntryMode ??
        (isDumbbell ? WeightEntryMode.perHand : WeightEntryMode.total);
    var restSeconds = existing?.restSeconds ?? exercise.defaultRestSeconds;

    final setsController = TextEditingController(
      text: (existing?.targetSets ?? (isCardio ? 1 : 3)).toString(),
    );
    final repsOrDurationController = TextEditingController(
      text: isCardio
          ? (((existing?.targetDurationSeconds ?? 1800) / 60).round()).toString()
          : (isTimed
              ? (existing?.targetDurationSeconds ?? 45).toString()
              : (existing?.targetRepsMin ?? 10).toString()),
    );
    final weightController = TextEditingController(
      text: existing?.targetWeightKg != null
          ? existing!.targetWeightKg!.toStringAsFixed(
              existing.targetWeightKg! % 1 == 0 ? 0 : 1,
            )
          : (isBodyweight || isTimed || isCardio
              ? '0'
              : (isDumbbell ? '10' : '20')),
    );

    final result = await showDialog<WorkoutProgramExercise>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedWeight = double.tryParse(
                weightController.text.trim().replaceAll(',', '.'),
              ) ??
              0.0;
          return AlertDialog(
            title: Text(
              exercise.localizedName(isTr ? 'tr' : 'en'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isCardio)
                    TextField(
                      key: const ValueKey('slot_config_reps_input'),
                      controller: repsOrDurationController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isTr ? 'Hedef Süre (dk)' : 'Target Duration (min)',
                        suffixText: isTr ? 'dk' : 'min',
                        isDense: true,
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('slot_config_sets_input'),
                            controller: setsController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isTr ? 'Set' : 'Sets',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('slot_config_reps_input'),
                            controller: repsOrDurationController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isTimed
                                  ? (isTr ? 'Süre (sn)' : 'Duration (s)')
                                  : (isTr ? 'Tekrar' : 'Reps'),
                              suffixText: isTimed ? 'sn' : null,
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isTimed) ...[
                      const SizedBox(height: 12),
                      if (isDumbbell) ...[
                        SegmentedButton<WeightEntryMode>(
                          segments: [
                            ButtonSegment<WeightEntryMode>(
                              value: WeightEntryMode.perHand,
                              label: Text(isTr ? 'Tek El (kg/el)' : 'Per Hand'),
                            ),
                            ButtonSegment<WeightEntryMode>(
                              value: WeightEntryMode.total,
                              label: Text(isTr ? 'Toplam' : 'Total'),
                            ),
                          ],
                          selected: {entryMode},
                          onSelectionChanged: (sel) => setDialogState(() {
                            entryMode = sel.first;
                          }),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        key: const ValueKey('slot_config_weight_input'),
                        controller: weightController,
                        onChanged: (_) => setDialogState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: isDumbbell
                              ? (entryMode == WeightEntryMode.perHand
                                  ? (isTr
                                      ? 'Tek Dambıl Ağırlığı (kg / el)'
                                      : 'Single Dumbbell Weight (kg / hand)')
                                  : (isTr
                                      ? 'Toplam Dambıl Ağırlığı (kg)'
                                      : 'Total Dumbbell Weight (kg)'))
                              : (isBodyweight
                                  ? (isTr
                                      ? 'Ek Ağırlık (kg, opsiyonel)'
                                      : 'Added Weight (kg, optional)')
                                  : (isTr
                                      ? 'Başlangıç Ağırlığı (kg)'
                                      : 'Starting Weight (kg)')),
                          suffixText: isDumbbell &&
                                  entryMode == WeightEntryMode.perHand
                              ? 'kg/el'
                              : 'kg',
                          helperText: isDumbbell &&
                                  entryMode == WeightEntryMode.perHand &&
                                  parsedWeight > 0
                              ? (isTr
                                  ? 'Toplam: ${(parsedWeight * 2).toStringAsFixed(parsedWeight % 1 == 0 ? 0 : 1)} kg (2×)'
                                  : 'Total: ${(parsedWeight * 2).toStringAsFixed(parsedWeight % 1 == 0 ? 0 : 1)} kg (2×)')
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
                            for (final delta in [2.5, 5.0, 10.0])
                              ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '+${delta % 1 == 0 ? delta.toInt() : delta} kg',
                                ),
                                onPressed: () {
                                  final next = parsedWeight + delta;
                                  setDialogState(() {
                                    weightController.text = next.toStringAsFixed(
                                      next % 1 == 0 ? 0 : 1,
                                    );
                                  });
                                },
                              ),
                          ],
                        ),
                      ],
                    ],
                  ],
                  const SizedBox(height: 12),
                  Text(
                    isTr ? 'Dinlenme Süresi (Kilit Ekranı)' : 'Rest Timer (Lock Screen)',
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sec in [45, 60, 90, 120, 180])
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text('${sec}s'),
                          selected: restSeconds == sec,
                          onSelected: (_) =>
                              setDialogState(() => restSeconds = sec),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(isTr ? 'İptal' : 'Cancel'),
              ),
              FilledButton(
                key: const ValueKey('slot_config_confirm_button'),
                onPressed: () {
                  final sets = isCardio
                      ? 1
                      : (int.tryParse(setsController.text.trim()) ?? 3)
                          .clamp(1, 12);
                  final rawSecondInput =
                      int.tryParse(repsOrDurationController.text.trim()) ??
                          (isCardio ? 30 : (isTimed ? 45 : 10));
                  final reps = isCardio
                      ? 1
                      : (isTimed ? 1 : rawSecondInput.clamp(1, 100));
                  final targetDurationSeconds = isCardio
                      ? (rawSecondInput.clamp(1, 240) * 60)
                      : (isTimed ? rawSecondInput.clamp(5, 600) : null);
                  final weight = (isCardio || isTimed)
                      ? 0.0
                      : double.tryParse(
                          weightController.text.trim().replaceAll(',', '.'),
                        );
                  Navigator.of(ctx).pop(
                    WorkoutProgramExercise(
                      exerciseId: exercise.id,
                      targetSets: sets,
                      targetRepsMin: reps,
                      targetRepsMax: reps,
                      restSeconds: restSeconds,
                      targetWeightKg:
                          (weight != null && weight >= 0) ? weight : null,
                      supersetGroupId: existing?.supersetGroupId,
                      exerciseNameTr: exercise.nameTr,
                      exerciseNameEn: exercise.nameEn,
                      equipment: exercise.equipment,
                      muscleGroups: exercise.muscleGroups,
                      trackingMode: trackingMode,
                      weightEntryMode: entryMode,
                      targetDurationSeconds: targetDurationSeconds,
                    ),
                  );
                },
                child: Text(isTr ? 'Kaydet' : 'Save'),
              ),
            ],
          );
        },
      ),
    );

    setsController.dispose();
    repsOrDurationController.dispose();
    weightController.dispose();
    return result;
  }

  void _toggleSupersetWithNext(int index) {
    final list = _days[_selectedDayIdx].exercises;
    if (index < 0 || index + 1 >= list.length) return;
    final current = list[index];
    final next = list[index + 1];

    setState(() {
      if (current.supersetGroupId != null &&
          current.supersetGroupId == next.supersetGroupId) {
        list[index] = current.copyWith(clearSupersetGroup: true);
        list[index + 1] = next.copyWith(clearSupersetGroup: true);
      } else {
        final groupId = 'ss_${DateTime.now().millisecondsSinceEpoch}_$index';
        final syncedSets = current.targetSets;
        list[index] = current.copyWith(supersetGroupId: groupId);
        list[index + 1] = next.copyWith(
          supersetGroupId: groupId,
          targetSets: syncedSets,
        );
      }
    });
  }

  void _moveExercise(int index, int delta) {
    final list = _days[_selectedDayIdx].exercises;
    final target = index + delta;
    if (target < 0 || target >= list.length) return;
    setState(() {
      final item = list.removeAt(index);
      list.insert(target, item);
    });
  }

  Future<void> _pickExerciseForCurrentDay() async {
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    Exercise? picked;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ExerciseCatalogSheet(
        onExerciseSelected: (Exercise ex) {
          picked = ex;
        },
      ),
    );
    if (picked == null || !mounted) return;
    final configured = await _showExerciseConfigDialog(
      exercise: picked!,
      isTr: isTr,
    );
    if (configured != null && mounted) {
      setState(() {
        _days[_selectedDayIdx].exercises.add(configured);
        _errorText = null;
      });
    }
  }

  Future<void> _saveProgram(bool isTr) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _errorText = isTr
            ? 'Lütfen programa bir isim verin (örn. Benim 3 Günlük Programım).'
            : 'Please enter a program name.';
      });
      return;
    }
    final nonEmptyDays =
        _days.where((d) => d.exercises.isNotEmpty).toList(growable: false);
    if (nonEmptyDays.isEmpty) {
      setState(() {
        _errorText = isTr
            ? 'En az 1 güne egzersiz eklemelisiniz.'
            : 'Add at least one exercise to a day.';
      });
      return;
    }

    final program = WorkoutProgram(
      id: widget.existingProgram?.id ??
          'custom_prog_${DateTime.now().millisecondsSinceEpoch}',
      nameTr: name,
      nameEn: name,
      descriptionTr:
          '${nonEmptyDays.length} günlük özel antrenman programın.',
      descriptionEn: 'Your ${nonEmptyDays.length}-day custom training split.',
      daysPerWeek: nonEmptyDays.length,
      levelTr: 'Özel',
      levelEn: 'Custom',
      isCustom: true,
      days: [
        for (var i = 0; i < nonEmptyDays.length; i++)
          WorkoutProgramDay(
            id: nonEmptyDays[i].id,
            nameTr: nonEmptyDays[i].name,
            nameEn: nonEmptyDays[i].name,
            focusTr: '${nonEmptyDays[i].exercises.length} Hareket',
            focusEn: '${nonEmptyDays[i].exercises.length} Exercises',
            estimatedMinutes:
                (nonEmptyDays[i].exercises.length * 10).clamp(30, 90),
            exercises: List<WorkoutProgramExercise>.unmodifiable(
              nonEmptyDays[i].exercises,
            ),
          ),
      ],
    );

    await ref
        .read(workoutProgramControllerProvider.notifier)
        .saveCustomProgram(program);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final lang = Localizations.localeOf(context).languageCode;
    final isTr = lang == 'tr';
    final currentDay = _days[_selectedDayIdx];
    final allExercises = ref.watch(workoutControllerProvider).allExercises;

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
                      _isEditing
                          ? (isTr ? 'Programı Düzenle' : 'Edit Custom Program')
                          : (isTr
                              ? 'Kendi Programını Oluştur'
                              : 'Create Custom Program'),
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
              TextField(
                key: const ValueKey('custom_program_name_input'),
                controller: _nameController,
                onChanged: (_) => setState(() => _errorText = null),
                decoration: InputDecoration(
                  labelText: isTr ? 'Program Adı *' : 'Program Name *',
                  hintText: isTr
                      ? 'örn. Pzt-Çar-Cum Güç & Hipertrofi'
                      : 'e.g. Mon-Wed-Fri Strength',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),

              // Day selector chips + Add day
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _days.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            '${_days[i].name} (${_days[i].exercises.length})',
                          ),
                          selected: _selectedDayIdx == i,
                          onSelected: (_) => setState(() => _selectedDayIdx = i),
                        ),
                      ),
                    if (_days.length < 7)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 16),
                        label: Text(isTr ? 'Gün Ekle' : 'Add Day'),
                        onPressed: () => setState(() {
                          _days.add(
                            _EditableProgramDay(
                              id: 'custom_day_${DateTime.now().millisecondsSinceEpoch}',
                              name: isTr
                                  ? 'Gün ${_days.length + 1}'
                                  : 'Day ${_days.length + 1}',
                              exercises: [],
                            ),
                          );
                          _selectedDayIdx = _days.length - 1;
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${currentDay.name} — ${isTr ? 'Hareketler' : 'Exercises'}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('custom_program_add_exercise_button'),
                    onPressed: _pickExerciseForCurrentDay,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(isTr ? 'Hareket Ekle' : 'Add Exercise'),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (currentDay.exercises.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    isTr
                        ? 'Bu güne henüz hareket eklenmedi. "Hareket Ekle" ile egzersiz rehberinden seçebilirsin.'
                        : 'No exercises added for this day yet.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < currentDay.exercises.length; i++)
                      Builder(
                        builder: (context) {
                          final slot = currentDay.exercises[i];
                          final ex = WorkoutExerciseResolver.resolveSlot(
                            slot,
                            allExercises: allExercises,
                          );
                          final exName = ex.localizedName(lang);
                          final isLinkedWithNext = i + 1 <
                                  currentDay.exercises.length &&
                              slot.supersetGroupId != null &&
                              slot.supersetGroupId ==
                                  currentDay.exercises[i + 1].supersetGroupId;
                          final isInSuperset = slot.supersetGroupId != null;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isInSuperset
                                  ? colorScheme.primaryContainer
                                      .withValues(alpha: 0.32)
                                  : (tokens?.mutedSurface ??
                                      colorScheme.surfaceContainerHighest),
                              borderRadius: BorderRadius.circular(12),
                              border: isInSuperset
                                  ? Border.all(
                                      color: colorScheme.primary
                                          .withValues(alpha: 0.55),
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () async {
                                      final updated =
                                          await _showExerciseConfigDialog(
                                        exercise: ex,
                                        isTr: isTr,
                                        existing: slot,
                                      );
                                      if (updated != null && mounted) {
                                        setState(() {
                                          currentDay.exercises[i] = updated;
                                        });
                                      }
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (isInSuperset)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 2,
                                            ),
                                            child: Text(
                                              isTr
                                                  ? '⚡ SÜPER SET'
                                                  : '⚡ SUPERSET',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                        Text(
                                          exName,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${slot.repRangeLabel} • ${slot.restSeconds}s',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (i > 0)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _moveExercise(i, -1),
                                    icon: const Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 16,
                                    ),
                                  ),
                                if (i + 1 < currentDay.exercises.length)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _moveExercise(i, 1),
                                    icon: const Icon(
                                      Icons.arrow_downward_rounded,
                                      size: 16,
                                    ),
                                  ),
                                if (i + 1 < currentDay.exercises.length)
                                  IconButton(
                                    key: ValueKey('toggle_superset_btn_$i'),
                                    visualDensity: VisualDensity.compact,
                                    tooltip: isLinkedWithNext
                                        ? (isTr
                                            ? 'Süper Seti Ayır'
                                            : 'Unlink Superset')
                                        : (isTr
                                            ? 'Alttakiyle Süper Set Yap'
                                            : 'Pair as Superset'),
                                    onPressed: () =>
                                        _toggleSupersetWithNext(i),
                                    icon: Icon(
                                      isLinkedWithNext
                                          ? Icons.link_off_rounded
                                          : Icons.bolt_rounded,
                                      size: 19,
                                      color: isLinkedWithNext
                                          ? colorScheme.primary
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    setState(() {
                                      currentDay.exercises.removeAt(i);
                                    });
                                  },
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),

              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('custom_program_save_button'),
                  onPressed: () => _saveProgram(isTr),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    _isEditing
                        ? (isTr ? 'Değişiklikleri Kaydet' : 'Save Changes')
                        : (isTr
                            ? 'Programı Kaydet ve Aktif Yap'
                            : 'Save & Activate Program'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
