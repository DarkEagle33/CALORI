import 'package:flutter/foundation.dart';

import 'workout_calculator.dart';

/// Ten muscle/training groups supported by CALORI's exercise catalog.
enum MuscleGroup {
  chest,
  back,
  shoulders,
  biceps,
  triceps,
  legs,
  glutes,
  core,
  fullBody,
  cardio,
}

/// Equipment requirements for exercises.
enum ExerciseEquipment {
  barbell,
  dumbbell,
  cable,
  machine,
  kettlebell,
  bodyweight,
  cardioMachine,
}

/// Classification category for exercises.
enum ExerciseCategory {
  compound,
  isolation,
  bodyweight,
  coreStability,
  cardio,
}

/// Biomechanical tracking mode controlling which input controls and hints
/// are shown for an exercise during program building and active logging.
enum ExerciseTrackingMode {
  barbellTotal,
  dumbbellPerHand,
  machineOrCable,
  bodyweight,
  weightedBodyweight,
  timedIsometric,
  cardio,
}

/// Weight entry interpretation for bilateral dumbbell exercises.
enum WeightEntryMode {
  perHand,
  total,
}

/// Set classification badge inside a workout exercise.
enum WorkoutSetType {
  warmup,
  normal,
  dropSet,
  failure,
}

/// Immutable domain model representing an exercise in the catalog.
@immutable
class Exercise {
  const Exercise({
    required this.id,
    required this.nameEn,
    required this.nameTr,
    required this.muscleGroups,
    required this.equipment,
    required this.category,
    required this.instructionsEn,
    required this.instructionsTr,
    this.imageAssetRef,
    this.trackingMode,
    this.isDevelopmentMockData = true,
  });

  final String id;
  final String nameEn;
  final String nameTr;
  final List<MuscleGroup> muscleGroups;
  final ExerciseEquipment equipment;
  final ExerciseCategory category;
  final String instructionsEn;
  final String instructionsTr;
  final String? imageAssetRef;
  final ExerciseTrackingMode? trackingMode;
  final bool isDevelopmentMockData;

  /// Resolves the biomechanical tracking mode either from the explicit field
  /// or deterministically from category, equipment, and exercise name.
  ExerciseTrackingMode get resolvedTrackingMode {
    if (trackingMode != null) return trackingMode!;
    if (category == ExerciseCategory.cardio ||
        equipment == ExerciseEquipment.cardioMachine ||
        muscleGroups.contains(MuscleGroup.cardio)) {
      return ExerciseTrackingMode.cardio;
    }
    final lower = '${id.toLowerCase()} ${nameEn.toLowerCase()} ${nameTr.toLowerCase()}';
    if (lower.contains('plank') ||
        lower.contains('dead hang') ||
        lower.contains('wall sit') ||
        lower.contains('farmer')) {
      return ExerciseTrackingMode.timedIsometric;
    }
    switch (equipment) {
      case ExerciseEquipment.dumbbell:
      case ExerciseEquipment.kettlebell:
        return ExerciseTrackingMode.dumbbellPerHand;
      case ExerciseEquipment.barbell:
        return ExerciseTrackingMode.barbellTotal;
      case ExerciseEquipment.cable:
      case ExerciseEquipment.machine:
        return ExerciseTrackingMode.machineOrCable;
      case ExerciseEquipment.bodyweight:
        if (lower.contains('pull_up') ||
            lower.contains('pull-up') ||
            lower.contains('chin') ||
            lower.contains('dip') ||
            lower.contains('weighted')) {
          return ExerciseTrackingMode.weightedBodyweight;
        }
        return ExerciseTrackingMode.bodyweight;
      case ExerciseEquipment.cardioMachine:
        return ExerciseTrackingMode.cardio;
    }
  }

  /// Smart default rest duration (seconds) synced to Lock Screen Live Activity.
  int get defaultRestSeconds {
    if (resolvedTrackingMode == ExerciseTrackingMode.cardio) return 60;
    if (category == ExerciseCategory.compound &&
        equipment == ExerciseEquipment.barbell) {
      return 150;
    }
    if (category == ExerciseCategory.compound) return 90;
    return 60;
  }

  /// Whether this exercise is a cardio activity (used for Health deduplication).
  bool get isCardio =>
      resolvedTrackingMode == ExerciseTrackingMode.cardio ||
      category == ExerciseCategory.cardio ||
      muscleGroups.contains(MuscleGroup.cardio);

  String localizedName(String languageCode) {
    return languageCode == 'tr' ? nameTr : nameEn;
  }

  String localizedInstructions(String languageCode) {
    return languageCode == 'tr' ? instructionsTr : instructionsEn;
  }
}

/// Immutable domain model representing a single set within a workout exercise.
///
/// Incomplete sets (`isCompleted == false`) are never automatically counted
/// toward workout volume, completed set totals, or personal records.
@immutable
class WorkoutSet {
  const WorkoutSet({
    required this.id,
    required this.setNumber,
    required this.weightKg,
    required this.reps,
    this.rpe,
    this.isCompleted = false,
    this.notes,
    this.setType = WorkoutSetType.normal,
    this.weightEntryMode,
    this.durationSeconds,
    this.distanceKm,
    this.inclinePercent,
    this.speedKmh,
    this.estimatedCaloriesKcal,
    this.isAssisted = false,
  });

  final String id;
  final int setNumber;
  final double weightKg;
  final int reps;
  final double? rpe;
  final bool isCompleted;
  final String? notes;
  final WorkoutSetType setType;
  final WeightEntryMode? weightEntryMode;
  final int? durationSeconds;
  final double? distanceKm;
  final double? inclinePercent;
  final double? speedKmh;
  final double? estimatedCaloriesKcal;
  final bool isAssisted;

  /// Effective total load in kg (doubles per-hand dumbbell weight automatically).
  double get effectiveTotalWeightKg =>
      weightEntryMode == WeightEntryMode.perHand ? weightKg * 2.0 : weightKg;

  bool get isValid => WorkoutCalculator.isValidSet(this);

  bool get isCompletedAndValid =>
      WorkoutCalculator.isCompletedAndValidSet(this);

  /// Directly recorded set volume (`weightKg * reps`) if completed and valid; 0 otherwise.
  double get volumeKg => WorkoutCalculator.calculateSetVolumeKg(this);

  WorkoutSet copyWith({
    String? id,
    int? setNumber,
    double? weightKg,
    int? reps,
    double? rpe,
    bool clearRpe = false,
    bool? isCompleted,
    String? notes,
    WorkoutSetType? setType,
    WeightEntryMode? weightEntryMode,
    int? durationSeconds,
    double? distanceKm,
    double? inclinePercent,
    double? speedKmh,
    double? estimatedCaloriesKcal,
    bool? isAssisted,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      setNumber: setNumber ?? this.setNumber,
      weightKg: weightKg ?? this.weightKg,
      reps: reps ?? this.reps,
      rpe: clearRpe ? null : (rpe ?? this.rpe),
      isCompleted: isCompleted ?? this.isCompleted,
      notes: notes ?? this.notes,
      setType: setType ?? this.setType,
      weightEntryMode: weightEntryMode ?? this.weightEntryMode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      distanceKm: distanceKm ?? this.distanceKm,
      inclinePercent: inclinePercent ?? this.inclinePercent,
      speedKmh: speedKmh ?? this.speedKmh,
      estimatedCaloriesKcal:
          estimatedCaloriesKcal ?? this.estimatedCaloriesKcal,
      isAssisted: isAssisted ?? this.isAssisted,
    );
  }
}

/// An exercise entry inside a workout session containing ordered sets.
@immutable
class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    this.notes,
    this.supersetGroupId,
    this.restSeconds,
    this.weightEntryMode,
  });

  final String id;
  final Exercise exercise;
  final List<WorkoutSet> sets;
  final String? notes;
  final String? supersetGroupId;
  final int? restSeconds;
  final WeightEntryMode? weightEntryMode;

  int get effectiveRestSeconds => restSeconds ?? exercise.defaultRestSeconds;

  WeightEntryMode get effectiveWeightEntryMode =>
      weightEntryMode ??
      (exercise.resolvedTrackingMode == ExerciseTrackingMode.dumbbellPerHand
          ? WeightEntryMode.perHand
          : WeightEntryMode.total);

  bool get isSuperset =>
      supersetGroupId != null && supersetGroupId!.isNotEmpty;

  int get completedSetsCount =>
      WorkoutCalculator.calculateExerciseCompletedSets(this);

  int get completedRepsCount =>
      WorkoutCalculator.calculateExerciseCompletedReps(this);

  double get completedVolumeKg =>
      WorkoutCalculator.calculateExerciseVolumeKg(this);

  WorkoutExercise copyWith({
    String? id,
    Exercise? exercise,
    List<WorkoutSet>? sets,
    String? notes,
    String? supersetGroupId,
    bool clearSupersetGroup = false,
    int? restSeconds,
    WeightEntryMode? weightEntryMode,
  }) {
    return WorkoutExercise(
      id: id ?? this.id,
      exercise: exercise ?? this.exercise,
      sets: sets ?? this.sets,
      notes: notes ?? this.notes,
      supersetGroupId: clearSupersetGroup
          ? null
          : (supersetGroupId ?? this.supersetGroupId),
      restSeconds: restSeconds ?? this.restSeconds,
      weightEntryMode: weightEntryMode ?? this.weightEntryMode,
    );
  }
}

/// Complete workout session record (either active/in-progress or completed).
@immutable
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.dateKey,
    required this.titleEn,
    required this.titleTr,
    required this.startTime,
    this.endTime,
    required this.durationMinutes,
    required this.exercises,
    required this.isCompleted,
    this.notes,
    this.healthDeduplicationId,
    this.isDevelopmentMockData = true,
  });

  final String id;
  final String dateKey;
  final String titleEn;
  final String titleTr;
  final DateTime startTime;
  final DateTime? endTime;
  final int durationMinutes;
  final List<WorkoutExercise> exercises;
  final bool isCompleted;
  final String? notes;
  /// Explicit deduplication key for cardio sessions so Apple CoreMotion / Health
  /// Connect walking calories are never double-counted with workout cardio logs.
  final String? healthDeduplicationId;
  final bool isDevelopmentMockData;

  bool get containsCardio => exercises.any((we) => we.exercise.isCardio);

  String localizedTitle(String languageCode) {
    return languageCode == 'tr' ? titleTr : titleEn;
  }

  int get exerciseCount => exercises.length;

  int get totalCompletedSets =>
      WorkoutCalculator.calculateSessionCompletedSets(this);

  int get totalCompletedReps =>
      WorkoutCalculator.calculateSessionCompletedReps(this);

  double get totalVolumeKg =>
      WorkoutCalculator.calculateSessionVolumeKg(this);

  WorkoutSession copyWith({
    String? id,
    String? dateKey,
    String? titleEn,
    String? titleTr,
    DateTime? startTime,
    DateTime? endTime,
    int? durationMinutes,
    List<WorkoutExercise>? exercises,
    bool? isCompleted,
    String? notes,
    String? healthDeduplicationId,
    bool? isDevelopmentMockData,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      titleEn: titleEn ?? this.titleEn,
      titleTr: titleTr ?? this.titleTr,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      exercises: exercises ?? this.exercises,
      isCompleted: isCompleted ?? this.isCompleted,
      notes: notes ?? this.notes,
      healthDeduplicationId:
          healthDeduplicationId ?? this.healthDeduplicationId,
      isDevelopmentMockData:
          isDevelopmentMockData ?? this.isDevelopmentMockData,
    );
  }
}

/// Deterministic summary across a collection of completed workout sessions.
///
/// Intentionally excludes calorie expenditure estimates, which belong to a later
/// activity & energy calculation phase.
@immutable
class WorkoutSummary {
  const WorkoutSummary({
    required this.totalSessions,
    required this.totalDurationMinutes,
    required this.totalCompletedSets,
    required this.totalCompletedReps,
    required this.totalVolumeKg,
    required this.uniqueExerciseCount,
  });

  static const WorkoutSummary zero = WorkoutSummary(
    totalSessions: 0,
    totalDurationMinutes: 0,
    totalCompletedSets: 0,
    totalCompletedReps: 0,
    totalVolumeKg: 0.0,
    uniqueExerciseCount: 0,
  );

  final int totalSessions;
  final int totalDurationMinutes;
  final int totalCompletedSets;
  final int totalCompletedReps;
  final double totalVolumeKg;
  final int uniqueExerciseCount;
}

/// Exercise Personal Record distinguishing directly recorded values (`maxWeightKg`,
/// `maxSetVolumeKg`) from the clearly labeled estimated 1RM (`estimatedOneRepMaxKg`).
@immutable
class PersonalRecord {
  const PersonalRecord({
    required this.exerciseId,
    required this.exerciseNameEn,
    required this.exerciseNameTr,
    required this.maxWeightKg,
    required this.repsAtMaxWeight,
    required this.maxSetVolumeKg,
    required this.estimatedOneRepMaxKg,
    required this.achievedDateKey,
  });

  final String exerciseId;
  final String exerciseNameEn;
  final String exerciseNameTr;

  /// Directly recorded heaviest weight lifted in a completed valid set.
  final double maxWeightKg;

  /// Directly recorded repetitions performed at [maxWeightKg].
  final int repsAtMaxWeight;

  /// Directly recorded highest single-set volume (`weightKg * reps`).
  final double maxSetVolumeKg;

  /// Clearly labeled estimated 1-Rep Max (Epley formula), separated from recorded values.
  final double estimatedOneRepMaxKg;

  final String achievedDateKey;

  String localizedExerciseName(String languageCode) {
    return languageCode == 'tr' ? exerciseNameTr : exerciseNameEn;
  }
}

/// Cross-session performance snapshot for a single exercise on a given date.
@immutable
class ExercisePerformanceHistoryEntry {
  const ExercisePerformanceHistoryEntry({
    required this.sessionId,
    required this.dateKey,
    required this.completedSetsCount,
    required this.maxWeightKg,
    required this.totalVolumeKg,
  });

  final String sessionId;
  final String dateKey;
  final int completedSetsCount;
  final double maxWeightKg;
  final double totalVolumeKg;
}
