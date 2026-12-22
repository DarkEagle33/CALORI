import 'workout_models.dart';

/// Pure deterministic workout validation and calculation logic separated from UI widgets.
///
/// Rules:
/// - Validates weight (0–1000 kg), repetitions (1–500), RPE (1.0–10.0), and duration (0–1440 min).
/// - Only completed and valid sets (`isCompleted == true && isValidSet`) contribute to
///   completed set totals, total repetitions, lifted volume, and personal records.
/// - Never automatically marks incomplete sets as completed.
/// - Never invents calories burned from workout duration or volume.
abstract final class WorkoutCalculator {
  static const double minWeightKg = 0.0;
  static const double maxWeightKg = 1000.0;
  static const int minReps = 1;
  static const int maxReps = 500;
  static const double minRpe = 1.0;
  static const double maxRpe = 10.0;
  static const int minDurationMinutes = 0;
  static const int maxDurationMinutes = 1440;

  static double roundMetric(double value) {
    return (value * 10.0).roundToDouble() / 10.0;
  }

  static bool isValidWeightKg(double? weightKg) {
    if (weightKg == null || weightKg.isNaN || weightKg.isInfinite) {
      return false;
    }
    return weightKg >= minWeightKg && weightKg <= maxWeightKg;
  }

  static bool isValidReps(int? reps) {
    if (reps == null) {
      return false;
    }
    return reps >= minReps && reps <= maxReps;
  }

  static bool isValidRpe(double? rpe) {
    if (rpe == null) {
      return true; // RPE is optional
    }
    if (rpe.isNaN || rpe.isInfinite) {
      return false;
    }
    return rpe >= minRpe && rpe <= maxRpe;
  }

  static bool isValidDurationMinutes(int? durationMinutes) {
    if (durationMinutes == null) {
      return false;
    }
    return durationMinutes >= minDurationMinutes &&
        durationMinutes <= maxDurationMinutes;
  }

  static bool isValidSet(WorkoutSet workoutSet) {
    final hasDuration =
        workoutSet.durationSeconds != null && workoutSet.durationSeconds! > 0;
    final repsOrDurationValid =
        isValidReps(workoutSet.reps) || (hasDuration && workoutSet.reps >= 0);
    return isValidWeightKg(workoutSet.weightKg) &&
        repsOrDurationValid &&
        isValidRpe(workoutSet.rpe);
  }

  static bool isCompletedAndValidSet(WorkoutSet workoutSet) {
    return workoutSet.isCompleted && isValidSet(workoutSet);
  }

  /// Calculates lifted volume (`effectiveTotalWeightKg * reps`) for a single set if completed and valid.
  static double calculateSetVolumeKg(WorkoutSet workoutSet) {
    if (!isCompletedAndValidSet(workoutSet)) {
      return 0.0;
    }
    return roundMetric(workoutSet.effectiveTotalWeightKg * workoutSet.reps);
  }

  /// Calculates estimated 1RM using Epley formula (`weight * (1 + reps / 30)`).
  /// Clearly distinguished from directly recorded max weight.
  static double calculateEstimatedOneRepMax(double weightKg, int reps) {
    if (!isValidWeightKg(weightKg) || !isValidReps(reps) || weightKg <= 0) {
      return 0.0;
    }
    if (reps == 1) {
      return roundMetric(weightKg);
    }
    return roundMetric(weightKg * (1.0 + (reps / 30.0)));
  }

  static int calculateExerciseCompletedSets(WorkoutExercise workoutExercise) {
    return workoutExercise.sets.where(isCompletedAndValidSet).length;
  }

  static int calculateExerciseCompletedReps(WorkoutExercise workoutExercise) {
    var totalReps = 0;
    for (final s in workoutExercise.sets) {
      if (isCompletedAndValidSet(s)) {
        totalReps += s.reps;
      }
    }
    return totalReps;
  }

  static double calculateExerciseVolumeKg(WorkoutExercise workoutExercise) {
    var volume = 0.0;
    for (final s in workoutExercise.sets) {
      volume += calculateSetVolumeKg(s);
    }
    return roundMetric(volume);
  }

  static int calculateSessionCompletedSets(WorkoutSession session) {
    var totalSets = 0;
    for (final ex in session.exercises) {
      totalSets += calculateExerciseCompletedSets(ex);
    }
    return totalSets;
  }

  static int calculateSessionCompletedReps(WorkoutSession session) {
    var totalReps = 0;
    for (final ex in session.exercises) {
      totalReps += calculateExerciseCompletedReps(ex);
    }
    return totalReps;
  }

  static double calculateSessionVolumeKg(WorkoutSession session) {
    var totalVolume = 0.0;
    for (final ex in session.exercises) {
      totalVolume += calculateExerciseVolumeKg(ex);
    }
    return roundMetric(totalVolume);
  }

  /// Calculates aggregate statistics across completed workout sessions.
  static WorkoutSummary calculateWorkoutSummary(
    Iterable<WorkoutSession> sessions,
  ) {
    final completedSessions = sessions
        .where(
          (s) =>
              s.isCompleted &&
              isValidDurationMinutes(s.durationMinutes) &&
              s.totalCompletedSets > 0,
        )
        .toList(growable: false);

    if (completedSessions.isEmpty) {
      return WorkoutSummary.zero;
    }

    var durationMinutes = 0;
    var completedSets = 0;
    var completedReps = 0;
    var volumeKg = 0.0;
    final uniqueExerciseIds = <String>{};

    for (final session in completedSessions) {
      durationMinutes += session.durationMinutes;
      completedSets += session.totalCompletedSets;
      completedReps += session.totalCompletedReps;
      volumeKg += session.totalVolumeKg;
      for (final workoutExercise in session.exercises) {
        if (workoutExercise.completedSetsCount > 0) {
          uniqueExerciseIds.add(workoutExercise.exercise.id);
        }
      }
    }

    return WorkoutSummary(
      totalSessions: completedSessions.length,
      totalDurationMinutes: durationMinutes,
      totalCompletedSets: completedSets,
      totalCompletedReps: completedReps,
      totalVolumeKg: roundMetric(volumeKg),
      uniqueExerciseCount: uniqueExerciseIds.length,
    );
  }

  /// Computes personal records per exercise across completed sessions.
  static Map<String, PersonalRecord> calculatePersonalRecords(
    Iterable<WorkoutSession> sessions,
  ) {
    final records = <String, PersonalRecord>{};

    for (final session in sessions) {
      if (!session.isCompleted) {
        continue;
      }
      for (final workoutExercise in session.exercises) {
        final exercise = workoutExercise.exercise;
        for (final setItem in workoutExercise.sets) {
          if (!isCompletedAndValidSet(setItem)) {
            continue;
          }
          final setVol = calculateSetVolumeKg(setItem);
          final est1Rm = calculateEstimatedOneRepMax(
            setItem.weightKg,
            setItem.reps,
          );
          final existing = records[exercise.id];

          if (existing == null) {
            records[exercise.id] = PersonalRecord(
              exerciseId: exercise.id,
              exerciseNameEn: exercise.nameEn,
              exerciseNameTr: exercise.nameTr,
              maxWeightKg: setItem.weightKg,
              repsAtMaxWeight: setItem.reps,
              maxSetVolumeKg: setVol,
              estimatedOneRepMaxKg: est1Rm,
              achievedDateKey: session.dateKey,
            );
          } else {
            final isHeavier = setItem.weightKg > existing.maxWeightKg ||
                (setItem.weightKg == existing.maxWeightKg &&
                    setItem.reps > existing.repsAtMaxWeight);
            final nextMaxWeight =
                isHeavier ? setItem.weightKg : existing.maxWeightKg;
            final nextRepsAtMax =
                isHeavier ? setItem.reps : existing.repsAtMaxWeight;
            final nextDateKey =
                isHeavier ? session.dateKey : existing.achievedDateKey;
            final nextMaxVolume = setVol > existing.maxSetVolumeKg
                ? setVol
                : existing.maxSetVolumeKg;
            final nextEst1Rm = est1Rm > existing.estimatedOneRepMaxKg
                ? est1Rm
                : existing.estimatedOneRepMaxKg;

            records[exercise.id] = PersonalRecord(
              exerciseId: exercise.id,
              exerciseNameEn: exercise.nameEn,
              exerciseNameTr: exercise.nameTr,
              maxWeightKg: nextMaxWeight,
              repsAtMaxWeight: nextRepsAtMax,
              maxSetVolumeKg: nextMaxVolume,
              estimatedOneRepMaxKg: nextEst1Rm,
              achievedDateKey: nextDateKey,
            );
          }
        }
      }
    }

    return records;
  }

  /// Extracts chronological performance history for a specific exercise across completed sessions.
  static List<ExercisePerformanceHistoryEntry> calculateExerciseHistory(
    String exerciseId,
    Iterable<WorkoutSession> sessions,
  ) {
    final entries = <ExercisePerformanceHistoryEntry>[];
    for (final session in sessions) {
      if (!session.isCompleted) {
        continue;
      }
      var completedSets = 0;
      var maxWeight = 0.0;
      var totalVolume = 0.0;

      for (final workoutExercise in session.exercises) {
        if (workoutExercise.exercise.id != exerciseId) {
          continue;
        }
        for (final s in workoutExercise.sets) {
          if (isCompletedAndValidSet(s)) {
            completedSets += 1;
            if (s.weightKg > maxWeight) {
              maxWeight = s.weightKg;
            }
            totalVolume += calculateSetVolumeKg(s);
          }
        }
      }

      if (completedSets > 0) {
        entries.add(
          ExercisePerformanceHistoryEntry(
            sessionId: session.id,
            dateKey: session.dateKey,
            completedSetsCount: completedSets,
            maxWeightKg: maxWeight,
            totalVolumeKg: roundMetric(totalVolume),
          ),
        );
      }
    }

    entries.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return entries;
  }
}
