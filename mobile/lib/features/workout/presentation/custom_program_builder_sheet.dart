import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_program_controller.dart';
import '../domain/exercise_guide_catalog.dart';
import '../domain/workout_models.dart';
import '../domain/workout_program_models.dart';
import 'exercise_catalog_sheet.dart';

/// Modal sheet enabling users to build and persist their own custom workout routine
/// (e.g. Mon / Wed / Fri split with custom exercises and target sets/reps).
class CustomProgramBuilderSheet extends ConsumerStatefulWidget {
  const CustomProgramBuilderSheet({super.key});

  @override
  ConsumerState<CustomProgramBuilderSheet> createState() =>
      _CustomProgramBuilderSheetState();
}

class _EditableProgramDay {
  _EditableProgramDay({
    required this.name,
    required this.exercises,
  });

  String name;
  List<WorkoutProgramExercise> exercises;
}

class _CustomProgramBuilderSheetState
    extends ConsumerState<CustomProgramBuilderSheet> {
  final TextEditingController _nameController = TextEditingController();
  final List<_EditableProgramDay> _days = [
    _EditableProgramDay(name: 'Gün 1 (Pazartesi)', exercises: []),
    _EditableProgramDay(name: 'Gün 2 (Çarşamba)', exercises: []),
    _EditableProgramDay(name: 'Gün 3 (Cuma)', exercises: []),
  ];
  int _selectedDayIdx = 0;
  String? _errorText;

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
    final setsController = TextEditingController(
      text: (existing?.targetSets ?? 3).toString(),
    );
    final repsController = TextEditingController(
      text: (existing?.targetRepsMin ?? 10).toString(),
    );
    final weightController = TextEditingController(
      text: existing?.targetWeightKg != null
          ? existing!.targetWeightKg!.toStringAsFixed(
              existing.targetWeightKg! % 1 == 0 ? 0 : 1,
            )
          : (exercise.equipment == ExerciseEquipment.bodyweight ? '0' : '20'),
    );

    final result = await showDialog<WorkoutProgramExercise>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          exercise.localizedName(isTr ? 'tr' : 'en'),
          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                    controller: repsController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isTr ? 'Tekrar' : 'Reps',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('slot_config_weight_input'),
              controller: weightController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: isTr ? 'Başlangıç Ağırlığı (kg)' : 'Starting Weight (kg)',
                suffixText: 'kg',
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isTr ? 'İptal' : 'Cancel'),
          ),
          FilledButton(
            key: const ValueKey('slot_config_confirm_button'),
            onPressed: () {
              final sets =
                  (int.tryParse(setsController.text.trim()) ?? 3).clamp(1, 12);
              final reps =
                  (int.tryParse(repsController.text.trim()) ?? 10).clamp(1, 100);
              final weight = double.tryParse(
                weightController.text.trim().replaceAll(',', '.'),
              );
              Navigator.of(ctx).pop(
                WorkoutProgramExercise(
                  exerciseId: exercise.id,
                  targetSets: sets,
                  targetRepsMin: reps,
                  targetRepsMax: reps,
                  restSeconds: existing?.restSeconds ?? 90,
                  targetWeightKg: (weight != null && weight >= 0) ? weight : null,
                  supersetGroupId: existing?.supersetGroupId,
                ),
              );
            },
            child: Text(isTr ? 'Ekle' : 'Save'),
          ),
        ],
      ),
    );

    setsController.dispose();
    repsController.dispose();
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
      id: 'custom_prog_${DateTime.now().millisecondsSinceEpoch}',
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
            id: 'custom_day_${i + 1}',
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
                      isTr ? 'Kendi Programını Oluştur' : 'Create Custom Program',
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
                    if (_days.length < 6)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 16),
                        label: Text(isTr ? 'Gün Ekle' : 'Add Day'),
                        onPressed: () => setState(() {
                          _days.add(
                            _EditableProgramDay(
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
                          final ex =
                              ExerciseGuideCatalog.findById(slot.exerciseId);
                          final exName =
                              ex?.localizedName(lang) ?? slot.exerciseId;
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
                                    onTap: ex != null
                                        ? () async {
                                            final updated =
                                                await _showExerciseConfigDialog(
                                              exercise: ex,
                                              isTr: isTr,
                                              existing: slot,
                                            );
                                            if (updated != null && mounted) {
                                              setState(() {
                                                currentDay.exercises[i] =
                                                    updated;
                                              });
                                            }
                                          }
                                        : null,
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
                    isTr ? 'Programı Kaydet ve Aktif Yap' : 'Save & Activate Program',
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
