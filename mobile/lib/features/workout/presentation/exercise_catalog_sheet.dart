import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/workout_controller.dart';
import '../domain/exercise_guide_catalog.dart';
import '../domain/workout_models.dart';
import 'exercise_demo_player.dart';
import 'exercise_detail_sheet.dart';

/// Helper to localize [MuscleGroup] labels.
String localizedMuscleGroupName(AppLocalizations l10n, MuscleGroup group) {
  switch (group) {
    case MuscleGroup.chest:
      return l10n.workoutMuscleChest;
    case MuscleGroup.back:
      return l10n.workoutMuscleBack;
    case MuscleGroup.shoulders:
      return l10n.workoutMuscleShoulders;
    case MuscleGroup.biceps:
      return l10n.workoutMuscleBiceps;
    case MuscleGroup.triceps:
      return l10n.workoutMuscleTriceps;
    case MuscleGroup.legs:
      return l10n.workoutMuscleLegs;
    case MuscleGroup.glutes:
      return l10n.workoutMuscleGlutes;
    case MuscleGroup.core:
      return l10n.workoutMuscleCore;
    case MuscleGroup.fullBody:
      return l10n.workoutMuscleFullBody;
    case MuscleGroup.cardio:
      return l10n.localeName.startsWith('tr') ? 'Kardiyo' : 'Cardio';
  }
}

/// Helper to localize [ExerciseEquipment] labels.
String localizedEquipmentName(
  AppLocalizations l10n,
  ExerciseEquipment equipment,
) {
  switch (equipment) {
    case ExerciseEquipment.barbell:
      return l10n.workoutEquipBarbell;
    case ExerciseEquipment.dumbbell:
      return l10n.workoutEquipDumbbell;
    case ExerciseEquipment.cable:
      return l10n.workoutEquipCable;
    case ExerciseEquipment.machine:
      return l10n.workoutEquipMachine;
    case ExerciseEquipment.kettlebell:
      return l10n.workoutEquipKettlebell;
    case ExerciseEquipment.bodyweight:
      return l10n.workoutEquipBodyweight;
    case ExerciseEquipment.cardioMachine:
      return l10n.localeName.startsWith('tr')
          ? 'Kardiyo Makinesi'
          : 'Cardio Machine';
  }
}

/// Modal bottom sheet for searching and filtering the local development exercise catalog
/// by name, muscle group, and equipment, and optionally adding an exercise to an active session.
class ExerciseCatalogSheet extends ConsumerStatefulWidget {
  const ExerciseCatalogSheet({
    super.key,
    this.onExerciseSelected,
  });

  final ValueChanged<Exercise>? onExerciseSelected;

  @override
  ConsumerState<ExerciseCatalogSheet> createState() =>
      _ExerciseCatalogSheetState();
}

class _ExerciseCatalogSheetState extends ConsumerState<ExerciseCatalogSheet> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(workoutControllerProvider).catalogSearchQuery;
    _searchController = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
                    child: Text(
                      l10n.workoutCatalogSheetTitle,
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
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens?.mutedSurface ??
                      colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.workoutCatalogDisclaimer,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('exercise_catalog_search_input'),
                controller: _searchController,
                onChanged: (value) =>
                    controller.updateCatalogFilter(query: value),
                decoration: InputDecoration(
                  hintText: l10n.workoutCatalogSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),

              // Muscle Group Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: const ValueKey('filter_muscle_all'),
                        label: Text(l10n.workoutFilterAllMuscleGroups),
                        selected: state.selectedMuscleFilter == null,
                        onSelected: (_) => controller.updateCatalogFilter(
                          clearMuscleGroup: true,
                        ),
                      ),
                    ),
                    for (final muscle in MuscleGroup.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey('filter_muscle_${muscle.name}'),
                          label: Text(localizedMuscleGroupName(l10n, muscle)),
                          selected: state.selectedMuscleFilter == muscle,
                          onSelected: (_) => controller.updateCatalogFilter(
                            muscleGroup: muscle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Equipment Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: const ValueKey('filter_equipment_all'),
                        label: Text(l10n.workoutFilterAllEquipment),
                        selected: state.selectedEquipmentFilter == null,
                        onSelected: (_) => controller.updateCatalogFilter(
                          clearEquipment: true,
                        ),
                      ),
                    ),
                    for (final equip in ExerciseEquipment.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey('filter_equipment_${equip.name}'),
                          label: Text(localizedEquipmentName(l10n, equip)),
                          selected: state.selectedEquipmentFilter == equip,
                          onSelected: (_) => controller.updateCatalogFilter(
                            equipment: equip,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              Builder(
                builder: (context) {
                  final isDevMode =
                      ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
                  String canonicalKey(Exercise ex) {
                    String norm(String s) => s
                        .toLowerCase()
                        .replaceAll(RegExp(r'\([^)]*\)'), '')
                        .replaceAll('İ', 'i')
                        .replaceAll('ı', 'i')
                        .replaceAll('ğ', 'g')
                        .replaceAll('ü', 'u')
                        .replaceAll('ş', 's')
                        .replaceAll('ö', 'o')
                        .replaceAll('ç', 'c')
                        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
                        .trim();
                    final en = norm(ex.nameEn);
                    if (en.isNotEmpty) return en;
                    return norm(ex.nameTr);
                  }

                  List<Exercise> deduplicateByCanonicalName(
                    Iterable<Exercise> source,
                  ) {
                    final seen = <String, Exercise>{};
                    for (final ex in source) {
                      seen.putIfAbsent(canonicalKey(ex), () => ex);
                    }
                    return seen.values.toList();
                  }

                  final List<Exercise> displayExercises;
                  if (isDevMode) {
                    displayExercises = deduplicateByCanonicalName(
                      state.filteredExercises,
                    )..sort(
                        (a, b) => compareTurkishExerciseNames(
                          a.localizedName(languageCode),
                          b.localizedName(languageCode),
                        ),
                      );
                  } else {
                    // Combine rich Turkish exercise guide with backend items,
                    // deduplicating strictly by canonical normalized name so no
                    // exercise repeats across UUID vs slug catalogs.
                    final merged = deduplicateByCanonicalName([
                      ...ExerciseGuideCatalog.richExerciseCatalog,
                      ...state.filteredExercises,
                    ]);
                    final q = state.catalogSearchQuery.trim().toLowerCase();
                    displayExercises = merged.where((ex) {
                      if (state.selectedMuscleFilter != null &&
                          !ex.muscleGroups
                              .contains(state.selectedMuscleFilter)) {
                        return false;
                      }
                      if (state.selectedEquipmentFilter != null &&
                          ex.equipment != state.selectedEquipmentFilter) {
                        return false;
                      }
                      if (q.isNotEmpty) {
                        return ex.nameTr.toLowerCase().contains(q) ||
                            ex.nameEn.toLowerCase().contains(q);
                      }
                      return true;
                    }).toList()
                      ..sort(
                        (a, b) => compareTurkishExerciseNames(
                          a.localizedName(languageCode),
                          b.localizedName(languageCode),
                        ),
                      );
                  }

                  if (displayExercises.isEmpty) {
                    return Padding(
                      key: const ValueKey('exercise_catalog_empty_results'),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        l10n.workoutCatalogNoResults,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }

                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: displayExercises.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final exercise = displayExercises[index];
                        final muscleLabels = exercise.muscleGroups
                            .map((m) => localizedMuscleGroupName(l10n, m))
                            .join(', ');
                        final equipLabel = localizedEquipmentName(
                          l10n,
                          exercise.equipment,
                        );

                        void openDetail() {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            builder: (_) => ExerciseDetailSheet(
                              exercise: exercise,
                              onAddToWorkout: widget.onExerciseSelected != null
                                  ? () {
                                      widget.onExerciseSelected!(exercise);
                                      Navigator.of(context).pop();
                                    }
                                  : null,
                            ),
                          );
                        }

                        return ListTile(
                          key: ValueKey('catalog_exercise_tile_${exercise.id}'),
                          onTap: openDetail,
                          leading: ExerciseThumbnail(exercise: exercise),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          title: Text(
                            exercise.localizedName(languageCode),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$muscleLabels • $equipLabel',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                exercise.localizedInstructions(languageCode),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          trailing: widget.onExerciseSelected != null
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: languageCode == 'tr'
                                          ? 'Kas Haritası & Form'
                                          : 'Muscle Map & Form',
                                      onPressed: openDetail,
                                      icon: Icon(
                                        Icons.accessibility_new_rounded,
                                        size: 20,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                    FilledButton.tonal(
                                      key: ValueKey(
                                        'select_catalog_exercise_${exercise.id}',
                                      ),
                                      onPressed: () {
                                        widget.onExerciseSelected!(exercise);
                                        Navigator.of(context).pop();
                                      },
                                      child: Text(
                                        l10n.workoutAddExerciseToSessionAction,
                                      ),
                                    ),
                                  ],
                                )
                              : IconButton(
                                  tooltip: languageCode == 'tr'
                                      ? 'Kas Haritası & Form'
                                      : 'Muscle Map & Form',
                                  onPressed: openDetail,
                                  icon: Icon(
                                    Icons.accessibility_new_rounded,
                                    color: colorScheme.primary,
                                  ),
                                ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
