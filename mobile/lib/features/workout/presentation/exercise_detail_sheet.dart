import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../domain/exercise_guide_catalog.dart';
import '../domain/exercise_media_catalog.dart';
import '../domain/workout_models.dart';
import 'anatomical_muscle_map.dart';
import 'exercise_catalog_sheet.dart';
import 'exercise_demo_player.dart';

/// Rich Exercise Detail modal displaying the front/back interactive anatomical
/// muscle map, numbered execution steps, breathing/tempo cue, and common mistakes.
class ExerciseDetailSheet extends StatelessWidget {
  const ExerciseDetailSheet({
    super.key,
    required this.exercise,
    this.onAddToWorkout,
  });

  final Exercise exercise;
  final VoidCallback? onAddToWorkout;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final lang = Localizations.localeOf(context).languageCode;
    final isTr = lang == 'tr';

    final guide = ExerciseGuideCatalog.guideForExercise(exercise);
    final steps = guide.localizedSteps(lang);
    final mistakes = guide.localizedMistakes(lang);
    final categoryLabel = switch (exercise.category) {
      ExerciseCategory.compound => isTr ? 'Bileşik (Compound)' : 'Compound',
      ExerciseCategory.isolation => isTr ? 'İzolasyon' : 'Isolation',
      ExerciseCategory.bodyweight => isTr ? 'Vücut Ağırlığı' : 'Bodyweight',
      ExerciseCategory.coreStability => isTr ? 'Core Stabilite' : 'Core Stability',
      ExerciseCategory.cardio => isTr ? 'Kardiyo' : 'Cardio',
    };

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
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.localizedName(lang),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _InfoBadge(
                              icon: Icons.fitness_center_rounded,
                              label: localizedEquipmentName(
                                l10n,
                                exercise.equipment,
                              ),
                              color: colorScheme.primary,
                            ),
                            _InfoBadge(
                              icon: Icons.category_outlined,
                              label: categoryLabel,
                              color: colorScheme.secondary,
                            ),
                          ],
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
              const SizedBox(height: 14),

              // 0. Real 2-Frame Exercise Demonstration Photo Player (Path 1)
              if (ExerciseMediaCatalog.resolveForExercise(exercise) != null) ...[
                Text(
                  isTr ? 'Uygulama Gösterimi' : 'Exercise Demonstration',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                ExerciseDemoPlayer(exercise: exercise),
                const SizedBox(height: 14),
              ],

              // 1. V2 3D Anatomical Front & Back Muscle Map
              Text(
                isTr ? 'Çalışan Kas Grupları' : 'Target Muscle Groups',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              AnatomicalMuscleMap(
                primaryMuscles: guide.primaryMuscles,
                secondaryMuscles: guide.secondaryMuscles,
              ),
              const SizedBox(height: 14),

              // 2. Tempo & Breathing Cue
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        guide.localizedTempo(lang),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Numbered Execution Steps
              Text(
                isTr ? 'Yapılış Biçimi (Adım Adım)' : 'How to Perform',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens?.cardSurface ?? colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                steps[i],
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.45,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i < steps.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 4. Common Mistakes Warning Card
              Text(
                isTr ? 'Yapılmaması Gereken Yaygın Hatalar' : 'Common Mistakes to Avoid',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorScheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < mistakes.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 17,
                            color: colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              mistakes[i],
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.4,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i < mistakes.length - 1) const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),

              if (onAddToWorkout != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('exercise_detail_add_button'),
                    onPressed: () {
                      onAddToWorkout!();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: Text(
                      isTr ? 'Aktif Antrenmana Ekle' : 'Add to Active Workout',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
