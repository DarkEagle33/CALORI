import 'package:flutter/foundation.dart';

import '../../../features/workout/domain/workout_models.dart';
import 'json_numeric_parser.dart';

/// DTO corresponding to backend `ExerciseResponse` schema.
@immutable
class ExerciseDto {
  const ExerciseDto({
    required this.id,
    this.code,
    required this.nameEn,
    required this.nameTr,
    required this.primaryMuscleGroup,
    this.secondaryMuscleGroups,
    required this.equipment,
    required this.category,
    required this.instructionsEn,
    required this.instructionsTr,
    this.imageAssetPath,
    this.isMockCatalogItem = false,
    this.createdByUserId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? code;
  final String nameEn;
  final String nameTr;
  final String primaryMuscleGroup;
  final List<String>? secondaryMuscleGroups;
  final String equipment;
  final String category;
  final String instructionsEn;
  final String instructionsTr;
  final String? imageAssetPath;
  final bool isMockCatalogItem;
  final String? createdByUserId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ExerciseDto.fromJson(Map<String, dynamic> json) {
    List<String>? secondaries;
    final rawSecondaries = json['secondary_muscle_groups'];
    if (rawSecondaries is List) {
      secondaries = rawSecondaries.map((e) => e.toString()).toList();
    }

    return ExerciseDto(
      id: json['id'] as String,
      code: json['code'] as String?,
      nameEn: json['name_en'] as String,
      nameTr: json['name_tr'] as String,
      primaryMuscleGroup: json['primary_muscle_group'] as String,
      secondaryMuscleGroups: secondaries,
      equipment: json['equipment'] as String,
      category: json['category'] as String,
      instructionsEn: json['instructions_en'] as String,
      instructionsTr: json['instructions_tr'] as String,
      imageAssetPath: json['image_asset_path'] as String?,
      isMockCatalogItem: (json['is_mock_catalog_item'] as bool?) ?? false,
      createdByUserId: json['created_by_user_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (code != null) 'code': code,
      'name_en': nameEn,
      'name_tr': nameTr,
      'primary_muscle_group': primaryMuscleGroup,
      if (secondaryMuscleGroups != null)
        'secondary_muscle_groups': secondaryMuscleGroups,
      'equipment': equipment,
      'category': category,
      'instructions_en': instructionsEn,
      'instructions_tr': instructionsTr,
      if (imageAssetPath != null) 'image_asset_path': imageAssetPath,
      'is_mock_catalog_item': isMockCatalogItem,
      if (createdByUserId != null) 'created_by_user_id': createdByUserId,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [Exercise] model.
  Exercise toDomain() {
    MuscleGroup muscle = MuscleGroup.chest;
    for (final m in MuscleGroup.values) {
      if (m.name.toLowerCase() ==
          primaryMuscleGroup.replaceAll('_', '').toLowerCase()) {
        muscle = m;
        break;
      }
    }

    ExerciseEquipment eq = ExerciseEquipment.barbell;
    for (final e in ExerciseEquipment.values) {
      if (e.name.toLowerCase() == equipment.toLowerCase()) {
        eq = e;
        break;
      }
    }

    ExerciseCategory cat = ExerciseCategory.compound;
    final catNormalized = category.toLowerCase();
    if (catNormalized.contains('iso')) {
      cat = ExerciseCategory.isolation;
    } else if (catNormalized.contains('bodyweight')) {
      cat = ExerciseCategory.bodyweight;
    } else if (catNormalized.contains('core')) {
      cat = ExerciseCategory.coreStability;
    } else if (catNormalized.contains('cardio')) {
      cat = ExerciseCategory.cardio;
    }

    return Exercise(
      id: id,
      nameEn: nameEn,
      nameTr: nameTr,
      muscleGroups: [muscle],
      equipment: eq,
      category: cat,
      instructionsEn: instructionsEn,
      instructionsTr: instructionsTr,
      imageAssetRef: imageAssetPath,
      isDevelopmentMockData: isMockCatalogItem,
    );
  }

  /// Creates DTO from domain [Exercise] model.
  static ExerciseDto fromDomain(Exercise exercise) {
    return ExerciseDto(
      id: exercise.id,
      nameEn: exercise.nameEn,
      nameTr: exercise.nameTr,
      primaryMuscleGroup: exercise.muscleGroups.isNotEmpty
          ? exercise.muscleGroups.first.name
          : 'chest',
      equipment: exercise.equipment.name,
      category: exercise.category.name,
      instructionsEn: exercise.instructionsEn,
      instructionsTr: exercise.instructionsTr,
      imageAssetPath: exercise.imageAssetRef,
      isMockCatalogItem: exercise.isDevelopmentMockData,
    );
  }
}

/// DTO corresponding to backend `WorkoutSetResponse` schema.
@immutable
class WorkoutSetDto {
  const WorkoutSetDto({
    required this.id,
    this.workoutSessionExerciseId,
    this.userId,
    required this.setNumber,
    this.setType = 'working',
    this.weightKg,
    this.reps,
    this.durationSeconds,
    this.rpe,
    this.restSecondsTarget,
    this.isCompleted = false,
    this.completedAt,
    this.volumeKg = 0.0,
    this.estimated1rmKg,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? workoutSessionExerciseId;
  final String? userId;
  final int setNumber;
  final String setType;
  final double? weightKg;
  final int? reps;
  final int? durationSeconds;
  final double? rpe;
  final int? restSecondsTarget;
  final bool isCompleted;
  final DateTime? completedAt;
  final double volumeKg;
  final double? estimated1rmKg;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Whether this set represents a bodyweight movement (bodyweight type or zero external load).
  bool get isBodyweight =>
      setType.toLowerCase() == 'bodyweight' ||
      (weightKg == 0.0 && (reps ?? 0) > 0);

  /// Whether this set represents a warmup set.
  bool get isWarmup => setType.toLowerCase() == 'warmup';

  factory WorkoutSetDto.fromJson(Map<String, dynamic> json) {
    return WorkoutSetDto(
      id: json['id'] as String,
      workoutSessionExerciseId:
          json['workout_session_exercise_id'] as String?,
      userId: json['user_id'] as String?,
      setNumber: parseRequiredInt(json['set_number'], fieldName: 'set_number'),
      setType: (json['set_type'] as String?) ?? 'working',
      weightKg: parseNullableDouble(json['weight_kg']),
      reps: parseNullableInt(json['reps']),
      durationSeconds: parseNullableInt(json['duration_seconds']),
      rpe: parseNullableDouble(json['rpe']),
      restSecondsTarget: parseNullableInt(json['rest_seconds_target']),
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      volumeKg: parseNullableDouble(json['volume_kg']) ?? 0.0,
      estimated1rmKg: parseNullableDouble(json['estimated_1rm_kg']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (workoutSessionExerciseId != null)
        'workout_session_exercise_id': workoutSessionExerciseId,
      if (userId != null) 'user_id': userId,
      'set_number': setNumber,
      'set_type': setType,
      if (weightKg != null) 'weight_kg': weightKg,
      if (reps != null) 'reps': reps,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (rpe != null) 'rpe': rpe,
      if (restSecondsTarget != null)
        'rest_seconds_target': restSecondsTarget,
      'is_completed': isCompleted,
      if (completedAt != null) 'completed_at': completedAt!.toIso8601String(),
      'volume_kg': volumeKg,
      if (estimated1rmKg != null) 'estimated_1rm_kg': estimated1rmKg,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [WorkoutSet] model.
  WorkoutSet toDomain() {
    return WorkoutSet(
      id: id,
      setNumber: setNumber,
      weightKg: weightKg ?? 0.0,
      reps: reps ?? 0,
      rpe: rpe,
      isCompleted: isCompleted,
    );
  }

  /// Creates DTO from domain [WorkoutSet] model.
  static WorkoutSetDto fromDomain(
    WorkoutSet set, {
    String? sessionExerciseId,
    String? userId,
  }) {
    return WorkoutSetDto(
      id: set.id,
      workoutSessionExerciseId: sessionExerciseId,
      userId: userId,
      setNumber: set.setNumber,
      weightKg: set.weightKg,
      reps: set.reps,
      rpe: set.rpe,
      isCompleted: set.isCompleted,
      volumeKg: set.volumeKg,
    );
  }
}

/// DTO corresponding to backend `WorkoutSessionExerciseResponse` schema.
@immutable
class WorkoutSessionExerciseDto {
  const WorkoutSessionExerciseDto({
    required this.id,
    required this.workoutSessionId,
    required this.userId,
    this.exerciseId,
    required this.exerciseNameEnSnapshot,
    required this.exerciseNameTrSnapshot,
    required this.primaryMuscleGroupSnapshot,
    required this.equipmentSnapshot,
    required this.orderIndex,
    this.restTimerSeconds = 90,
    this.notes,
    this.sets = const [],
    this.completedSetsCount = 0,
    this.totalVolumeKg = 0.0,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String workoutSessionId;
  final String userId;
  final String? exerciseId;
  final String exerciseNameEnSnapshot;
  final String exerciseNameTrSnapshot;
  final String primaryMuscleGroupSnapshot;
  final String equipmentSnapshot;
  final int orderIndex;
  final int restTimerSeconds;
  final String? notes;
  final List<WorkoutSetDto> sets;
  final int completedSetsCount;
  final double totalVolumeKg;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory WorkoutSessionExerciseDto.fromJson(Map<String, dynamic> json) {
    final rawSets = json['sets'];
    final setList = <WorkoutSetDto>[];
    if (rawSets is List) {
      for (final s in rawSets) {
        if (s is Map<String, dynamic>) {
          setList.add(WorkoutSetDto.fromJson(s));
        }
      }
    }

    final exerciseMap = json['exercise'] as Map<String, dynamic>?;
    return WorkoutSessionExerciseDto(
      id: (json['id'] as String?) ?? '',
      workoutSessionId: (json['workout_session_id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      exerciseId: json['exercise_id'] as String?,
      exerciseNameEnSnapshot: (json['exercise_name_en_snapshot'] as String?) ??
          exerciseMap?['name_en'] as String? ??
          '',
      exerciseNameTrSnapshot: (json['exercise_name_tr_snapshot'] as String?) ??
          exerciseMap?['name_tr'] as String? ??
          '',
      primaryMuscleGroupSnapshot:
          (json['primary_muscle_group_snapshot'] as String?) ??
              exerciseMap?['primary_muscle_group'] as String? ??
              'chest',
      equipmentSnapshot: (json['equipment_snapshot'] as String?) ??
          exerciseMap?['equipment'] as String? ??
          'barbell',
      orderIndex: parseNullableInt(json['order_index']) ?? 0,
      restTimerSeconds:
          parseNullableInt(json['rest_timer_seconds']) ?? 90,
      notes: json['notes'] as String?,
      sets: setList,
      completedSetsCount:
          parseNullableInt(json['completed_sets_count']) ?? 0,
      totalVolumeKg: parseNullableDouble(json['total_volume_kg']) ?? 0.0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workout_session_id': workoutSessionId,
      'user_id': userId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      'exercise_name_en_snapshot': exerciseNameEnSnapshot,
      'exercise_name_tr_snapshot': exerciseNameTrSnapshot,
      'primary_muscle_group_snapshot': primaryMuscleGroupSnapshot,
      'equipment_snapshot': equipmentSnapshot,
      'order_index': orderIndex,
      'rest_timer_seconds': restTimerSeconds,
      if (notes != null) 'notes': notes,
      'sets': sets.map((e) => e.toJson()).toList(),
      'completed_sets_count': completedSetsCount,
      'total_volume_kg': totalVolumeKg,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [WorkoutExercise] model.
  WorkoutExercise toDomain([Exercise? catalogExercise]) {
    final fallbackExercise = Exercise(
      id: exerciseId ?? id,
      nameEn: exerciseNameEnSnapshot,
      nameTr: exerciseNameTrSnapshot,
      muscleGroups: [MuscleGroup.chest],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn: '',
      instructionsTr: '',
    );

    return WorkoutExercise(
      id: id,
      exercise: catalogExercise ?? fallbackExercise,
      sets: sets.map((s) => s.toDomain()).toList(),
      notes: notes,
    );
  }

  /// Creates DTO from domain [WorkoutExercise] model.
  static WorkoutSessionExerciseDto fromDomain({
    required WorkoutExercise exercise,
    required String sessionId,
    required String userId,
    required int orderIndex,
  }) {
    return WorkoutSessionExerciseDto(
      id: exercise.id,
      workoutSessionId: sessionId,
      userId: userId,
      exerciseId: exercise.exercise.id,
      exerciseNameEnSnapshot: exercise.exercise.nameEn,
      exerciseNameTrSnapshot: exercise.exercise.nameTr,
      primaryMuscleGroupSnapshot: exercise.exercise.muscleGroups.isNotEmpty
          ? exercise.exercise.muscleGroups.first.name
          : 'chest',
      equipmentSnapshot: exercise.exercise.equipment.name,
      orderIndex: orderIndex,
      sets: exercise.sets
          .map((s) => WorkoutSetDto.fromDomain(
                s,
                sessionExerciseId: exercise.id,
                userId: userId,
              ))
          .toList(),
      notes: exercise.notes,
    );
  }
}

/// DTO corresponding to backend `WorkoutSessionListItemResponse` / `WorkoutSessionDetailResponse`.
@immutable
class WorkoutSessionDto {
  const WorkoutSessionDto({
    required this.id,
    required this.userId,
    required this.title,
    required this.status,
    required this.startedAt,
    this.completedAt,
    this.cancelledAt,
    required this.activeDurationSeconds,
    this.estimatedCaloriesBurnedKcal,
    this.notes,
    this.exercises = const [],
    this.completedExerciseCount = 0,
    this.completedSetCount = 0,
    this.totalVolumeKg = 0.0,
    this.personalRecords = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String status;
  final DateTime startedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final int activeDurationSeconds;
  final int? estimatedCaloriesBurnedKcal;
  final String? notes;
  final List<WorkoutSessionExerciseDto> exercises;
  final int completedExerciseCount;
  final int completedSetCount;
  final double totalVolumeKg;
  final List<PersonalRecordDto> personalRecords;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory WorkoutSessionDto.fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'];
    final exerciseList = <WorkoutSessionExerciseDto>[];
    if (rawExercises is List) {
      for (final e in rawExercises) {
        if (e is Map<String, dynamic>) {
          exerciseList.add(WorkoutSessionExerciseDto.fromJson(e));
        }
      }
    }

    final rawPrs = json['personal_records'];
    final prList = <PersonalRecordDto>[];
    if (rawPrs is List) {
      for (final p in rawPrs) {
        if (p is Map<String, dynamic>) {
          prList.add(PersonalRecordDto.fromJson(p));
        }
      }
    }

    return WorkoutSessionDto(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      status: json['status'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      completedAt: json['completed_at'] != null
          ? DateTime.tryParse(json['completed_at'] as String)
          : null,
      cancelledAt: json['cancelled_at'] != null
          ? DateTime.tryParse(json['cancelled_at'] as String)
          : null,
      activeDurationSeconds: parseRequiredInt(
        json['active_duration_seconds'],
        fieldName: 'active_duration_seconds',
        fallback: 0,
      ),
      estimatedCaloriesBurnedKcal:
          parseNullableInt(json['estimated_calories_burned_kcal']),
      notes: json['notes'] as String?,
      exercises: exerciseList,
      completedExerciseCount:
          parseNullableInt(json['completed_exercise_count']) ??
              parseNullableInt(json['exercise_count']) ??
              0,
      completedSetCount:
          parseNullableInt(json['completed_set_count']) ?? 0,
      totalVolumeKg: parseNullableDouble(json['total_volume_kg']) ?? 0.0,
      personalRecords: prList,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'status': status,
      'started_at': startedAt.toIso8601String(),
      if (completedAt != null) 'completed_at': completedAt!.toIso8601String(),
      if (cancelledAt != null) 'cancelled_at': cancelledAt!.toIso8601String(),
      'active_duration_seconds': activeDurationSeconds,
      if (estimatedCaloriesBurnedKcal != null)
        'estimated_calories_burned_kcal': estimatedCaloriesBurnedKcal,
      if (notes != null) 'notes': notes,
      'exercises': exercises.map((e) => e.toJson()).toList(),
      'completed_exercise_count': completedExerciseCount,
      'completed_set_count': completedSetCount,
      'total_volume_kg': totalVolumeKg,
      'personal_records': personalRecords.map((e) => e.toJson()).toList(),
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  /// Converts DTO to domain [WorkoutSession] model.
  WorkoutSession toDomain([Map<String, Exercise>? exerciseCatalog]) {
    final dateKey = startedAt.toIso8601String().substring(0, 10);
    return WorkoutSession(
      id: id,
      dateKey: dateKey,
      titleEn: title,
      titleTr: title,
      startTime: startedAt,
      endTime: completedAt,
      durationMinutes: (activeDurationSeconds / 60).round(),
      exercises: exercises
          .map((e) => e.toDomain(
              (exerciseCatalog != null && e.exerciseId != null)
                  ? exerciseCatalog[e.exerciseId!]
                  : null))
          .toList(),
      isCompleted: status == 'completed',
      notes: notes,
      isDevelopmentMockData: false,
    );
  }
}

/// DTO corresponding to backend `PersonalRecordResponse` schema.
@immutable
class PersonalRecordDto {
  const PersonalRecordDto({
    required this.exerciseId,
    required this.exerciseNameEn,
    required this.exerciseNameTr,
    required this.maxWeightKg,
    required this.repsAtMaxWeight,
    required this.maxSetVolumeKg,
    required this.estimatedOneRepMaxKg,
    required this.achievedDate,
  });

  final String exerciseId;
  final String exerciseNameEn;
  final String exerciseNameTr;
  final double maxWeightKg;
  final int repsAtMaxWeight;
  final double maxSetVolumeKg;
  final double estimatedOneRepMaxKg;
  final String achievedDate;

  factory PersonalRecordDto.fromJson(Map<String, dynamic> json) {
    return PersonalRecordDto(
      exerciseId: json['exercise_id'] as String,
      exerciseNameEn: json['exercise_name_en'] as String,
      exerciseNameTr: json['exercise_name_tr'] as String,
      maxWeightKg:
          parseRequiredDouble(json['max_weight_kg'], fieldName: 'max_weight_kg'),
      repsAtMaxWeight: parseRequiredInt(
        json['reps_at_max_weight'],
        fieldName: 'reps_at_max_weight',
      ),
      maxSetVolumeKg: parseRequiredDouble(
        json['max_set_volume_kg'],
        fieldName: 'max_set_volume_kg',
      ),
      estimatedOneRepMaxKg: parseRequiredDouble(
        json['estimated_one_rep_max_kg'],
        fieldName: 'estimated_one_rep_max_kg',
      ),
      achievedDate: json['achieved_date'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exercise_id': exerciseId,
      'exercise_name_en': exerciseNameEn,
      'exercise_name_tr': exerciseNameTr,
      'max_weight_kg': maxWeightKg,
      'reps_at_max_weight': repsAtMaxWeight,
      'max_set_volume_kg': maxSetVolumeKg,
      'estimated_one_rep_max_kg': estimatedOneRepMaxKg,
      'achieved_date': achievedDate,
    };
  }
}
