import 'package:flutter/foundation.dart';

import 'workout_models.dart';

/// Performance summary from the user's most recent completed workout session
/// for a specific exercise, plus a deterministic Progressive Overload suggestion.
@immutable
class PreviousExercisePerformance {
  const PreviousExercisePerformance({
    required this.exerciseId,
    required this.lastWeightKg,
    required this.lastReps,
    required this.completedSetsCount,
    required this.suggestOverload,
    required this.suggestedNextWeightKg,
  });

  final String exerciseId;
  final double lastWeightKg;
  final int lastReps;
  final int completedSetsCount;
  final bool suggestOverload;
  final double suggestedNextWeightKg;

  String formattedSummary() {
    final w = lastWeightKg == lastWeightKg.roundToDouble()
        ? lastWeightKg.toStringAsFixed(0)
        : lastWeightKg.toStringAsFixed(1);
    return '$w kg × $lastReps';
  }
}

/// Recovery state for a single muscle group over the last 72 hours.
@immutable
class MuscleRecoveryStatus {
  const MuscleRecoveryStatus({
    required this.muscle,
    required this.recoveryPercent,
    required this.recentCompletedSets,
    required this.hoursSinceLastTrained,
  });

  final MuscleGroup muscle;

  /// 0 (freshly fatigued) to 100 (fully recovered & ready to train).
  final int recoveryPercent;
  final int recentCompletedSets;
  final double? hoursSinceLastTrained;

  bool get isReady => recoveryPercent >= 85;
  bool get isModerate => recoveryPercent >= 50 && recoveryPercent < 85;
  bool get isFatigued => recoveryPercent < 50;
}

class WorkoutIntelligence {
  /// Finds the most recent completed performance for [exerciseId] across [history].
  static PreviousExercisePerformance? findPreviousPerformance({
    required String exerciseId,
    required List<WorkoutSession> history,
    ExerciseEquipment? equipment,
  }) {
    final sorted = [...history]
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    for (final session in sorted) {
      for (final ex in session.exercises) {
        if (ex.exercise.id != exerciseId) continue;
        final completed =
            ex.sets.where((s) => s.isCompleted && s.reps > 0).toList();
        if (completed.isEmpty) continue;

        final bestSet = completed.reduce(
          (a, b) => (a.weightKg * a.reps) >= (b.weightKg * b.reps) ? a : b,
        );
        final allSetsCompleted = completed.length == ex.sets.length;
        final suggestOverload =
            allSetsCompleted && bestSet.weightKg > 0 && bestSet.reps >= 8;
        final increment = (equipment == ExerciseEquipment.barbell ||
                ex.exercise.equipment == ExerciseEquipment.barbell)
            ? 2.5
            : 2.0;

        return PreviousExercisePerformance(
          exerciseId: exerciseId,
          lastWeightKg: bestSet.weightKg,
          lastReps: bestSet.reps,
          completedSetsCount: completed.length,
          suggestOverload: suggestOverload,
          suggestedNextWeightKg:
              suggestOverload ? bestSet.weightKg + increment : bestSet.weightKg,
        );
      }
    }
    return null;
  }

  /// Computes 72-hour recovery percentage for each major muscle group based on
  /// completed sets in [history] (and optional [activeSession]).
  static List<MuscleRecoveryStatus> compute72hRecovery({
    required List<WorkoutSession> history,
    WorkoutSession? activeSession,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    const trackedMuscles = [
      MuscleGroup.chest,
      MuscleGroup.back,
      MuscleGroup.shoulders,
      MuscleGroup.biceps,
      MuscleGroup.triceps,
      MuscleGroup.legs,
      MuscleGroup.glutes,
      MuscleGroup.core,
    ];

    final allSessions = [
      ...history,
      ?activeSession,
    ];

    final results = <MuscleRecoveryStatus>[];
    for (final muscle in trackedMuscles) {
      var weightedFatigue = 0.0;
      var recentSets = 0;
      double? minHours;

      for (final session in allSessions) {
        final sessionTime = session.endTime ?? session.startTime;
        final hoursAgo =
            referenceNow.difference(sessionTime).inMinutes.abs() / 60.0;
        if (hoursAgo > 72.0) continue;

        for (final ex in session.exercises) {
          final groups = ex.exercise.muscleGroups;
          if (groups.isEmpty) continue;
          final isPrimary = groups.first == muscle;
          final isSecondary = !isPrimary && groups.contains(muscle);
          if (!isPrimary && !isSecondary) continue;

          final completedCount = ex.sets.where((s) => s.isCompleted).length;
          if (completedCount == 0) continue;

          final weightFactor = isPrimary ? 1.0 : 0.45;
          final timeDecay = (1.0 - (hoursAgo / 72.0)).clamp(0.0, 1.0);
          weightedFatigue += completedCount * weightFactor * timeDecay * 12.0;
          recentSets += completedCount;
          if (minHours == null || hoursAgo < minHours) {
            minHours = hoursAgo;
          }
        }
      }

      final recoveryPct = (100.0 - weightedFatigue).round().clamp(10, 100);
      results.add(
        MuscleRecoveryStatus(
          muscle: muscle,
          recoveryPercent: recoveryPct,
          recentCompletedSets: recentSets,
          hoursSinceLastTrained: minHours,
        ),
      );
    }

    return results;
  }
}
