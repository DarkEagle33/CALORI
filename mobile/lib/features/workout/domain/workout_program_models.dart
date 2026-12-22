import 'package:flutter/foundation.dart';

import 'exercise_guide_catalog.dart';
import 'workout_models.dart';

/// 4-tier deterministic resolver for [WorkoutProgramExercise] slots so custom
/// programs never render raw UUIDs/slugs and never silently drop exercises.
abstract final class WorkoutExerciseResolver {
  static String _normalizeName(String input) {
    return input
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
  }

  static String _humanizeId(String id) {
    final cleaned = id
        .replaceFirst(RegExp(r'^ex_'), '')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim();
    if (cleaned.isEmpty) return 'Exercise';
    return cleaned
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  /// Resolves [slot] via:
  /// 1) [ExerciseGuideCatalog.findById]
  /// 2) Unfiltered [allExercises] by ID
  /// 3) Normalized name match across catalog + [allExercises]
  /// 4) Synthetic [Exercise] constructed from persisted snapshot fields
  static Exercise resolveSlot(
    WorkoutProgramExercise slot, {
    Iterable<Exercise> allExercises = const [],
  }) {
    // Tier 1: Rich local guide catalog by ID
    final fromCatalog = ExerciseGuideCatalog.findById(slot.exerciseId);
    if (fromCatalog != null) return fromCatalog;

    // Tier 2: Unfiltered repository exercises by ID
    for (final ex in allExercises) {
      if (ex.id == slot.exerciseId) return ex;
    }

    // Tier 3: Normalized name match using persisted snapshot names
    final candidateNames = <String>{
      if (slot.exerciseNameEn != null && slot.exerciseNameEn!.trim().isNotEmpty)
        _normalizeName(slot.exerciseNameEn!),
      if (slot.exerciseNameTr != null && slot.exerciseNameTr!.trim().isNotEmpty)
        _normalizeName(slot.exerciseNameTr!),
    }..removeWhere((s) => s.isEmpty);

    if (candidateNames.isNotEmpty) {
      for (final ex in ExerciseGuideCatalog.richExerciseCatalog) {
        if (candidateNames.contains(_normalizeName(ex.nameEn)) ||
            candidateNames.contains(_normalizeName(ex.nameTr))) {
          return ex;
        }
      }
      for (final ex in allExercises) {
        if (candidateNames.contains(_normalizeName(ex.nameEn)) ||
            candidateNames.contains(_normalizeName(ex.nameTr))) {
          return ex;
        }
      }
    }

    // Tier 4: Synthetic Exercise from saved snapshot (never null, never raw UUID)
    final looksLikeUuid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(slot.exerciseId.trim());
    final fallbackTitle = looksLikeUuid ? 'Custom Exercise' : _humanizeId(slot.exerciseId);
    final nameTr = (slot.exerciseNameTr != null && slot.exerciseNameTr!.trim().isNotEmpty)
        ? slot.exerciseNameTr!.trim()
        : (slot.exerciseNameEn != null && slot.exerciseNameEn!.trim().isNotEmpty
            ? slot.exerciseNameEn!.trim()
            : (looksLikeUuid ? 'Özel Hareket' : fallbackTitle));
    final nameEn = (slot.exerciseNameEn != null && slot.exerciseNameEn!.trim().isNotEmpty)
        ? slot.exerciseNameEn!.trim()
        : (slot.exerciseNameTr != null && slot.exerciseNameTr!.trim().isNotEmpty
            ? slot.exerciseNameTr!.trim()
            : fallbackTitle);
    final equipment = slot.equipment ?? ExerciseEquipment.machine;
    final muscles = (slot.muscleGroups != null && slot.muscleGroups!.isNotEmpty)
        ? slot.muscleGroups!
        : const [MuscleGroup.fullBody];
    final category = slot.trackingMode == ExerciseTrackingMode.cardio ||
            muscles.contains(MuscleGroup.cardio)
        ? ExerciseCategory.cardio
        : (equipment == ExerciseEquipment.bodyweight
            ? ExerciseCategory.bodyweight
            : ExerciseCategory.compound);

    return Exercise(
      id: slot.exerciseId,
      nameEn: nameEn,
      nameTr: nameTr,
      muscleGroups: muscles,
      equipment: equipment,
      category: category,
      instructionsEn: 'Perform with controlled form and full range of motion.',
      instructionsTr: 'Kontrollü form ve tam hareket açıklığıyla uygula.',
      trackingMode: slot.trackingMode,
      isDevelopmentMockData: false,
    );
  }
}

/// A planned exercise slot inside a workout program day.
@immutable
class WorkoutProgramExercise {
  const WorkoutProgramExercise({
    required this.exerciseId,
    required this.targetSets,
    required this.targetRepsMin,
    required this.targetRepsMax,
    this.restSeconds = 90,
    this.targetWeightKg,
    this.supersetGroupId,
    this.exerciseNameTr,
    this.exerciseNameEn,
    this.equipment,
    this.muscleGroups,
    this.trackingMode,
    this.weightEntryMode,
    this.targetDurationSeconds,
  });

  final String exerciseId;
  final int targetSets;
  final int targetRepsMin;
  final int targetRepsMax;
  final int restSeconds;
  final double? targetWeightKg;
  final String? supersetGroupId;
  final String? exerciseNameTr;
  final String? exerciseNameEn;
  final ExerciseEquipment? equipment;
  final List<MuscleGroup>? muscleGroups;
  final ExerciseTrackingMode? trackingMode;
  final WeightEntryMode? weightEntryMode;
  final int? targetDurationSeconds;

  String get repRangeLabel {
    if (trackingMode == ExerciseTrackingMode.cardio) {
      final mins = ((targetDurationSeconds ?? (targetRepsMin * 60)) / 60).round();
      return '$mins dk';
    }
    if (trackingMode == ExerciseTrackingMode.timedIsometric) {
      final secs = targetDurationSeconds ?? targetRepsMin;
      return '$targetSets×${secs}sn';
    }
    final reps = targetRepsMin == targetRepsMax
        ? '$targetSets×$targetRepsMin'
        : '$targetSets×$targetRepsMin–$targetRepsMax';
    if (targetWeightKg != null && targetWeightKg! > 0) {
      final wStr = targetWeightKg!.toStringAsFixed(targetWeightKg! % 1 == 0 ? 0 : 1);
      final suffix = weightEntryMode == WeightEntryMode.perHand ? ' kg/el' : ' kg';
      return '$reps • $wStr$suffix';
    }
    return reps;
  }

  WorkoutProgramExercise copyWith({
    String? exerciseId,
    int? targetSets,
    int? targetRepsMin,
    int? targetRepsMax,
    int? restSeconds,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    String? supersetGroupId,
    bool clearSupersetGroup = false,
    String? exerciseNameTr,
    String? exerciseNameEn,
    ExerciseEquipment? equipment,
    List<MuscleGroup>? muscleGroups,
    ExerciseTrackingMode? trackingMode,
    WeightEntryMode? weightEntryMode,
    int? targetDurationSeconds,
  }) {
    return WorkoutProgramExercise(
      exerciseId: exerciseId ?? this.exerciseId,
      targetSets: targetSets ?? this.targetSets,
      targetRepsMin: targetRepsMin ?? this.targetRepsMin,
      targetRepsMax: targetRepsMax ?? this.targetRepsMax,
      restSeconds: restSeconds ?? this.restSeconds,
      targetWeightKg:
          clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      supersetGroupId: clearSupersetGroup
          ? null
          : (supersetGroupId ?? this.supersetGroupId),
      exerciseNameTr: exerciseNameTr ?? this.exerciseNameTr,
      exerciseNameEn: exerciseNameEn ?? this.exerciseNameEn,
      equipment: equipment ?? this.equipment,
      muscleGroups: muscleGroups ?? this.muscleGroups,
      trackingMode: trackingMode ?? this.trackingMode,
      weightEntryMode: weightEntryMode ?? this.weightEntryMode,
      targetDurationSeconds:
          targetDurationSeconds ?? this.targetDurationSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'targetSets': targetSets,
        'targetRepsMin': targetRepsMin,
        'targetRepsMax': targetRepsMax,
        'restSeconds': restSeconds,
        if (targetWeightKg != null) 'targetWeightKg': targetWeightKg,
        if (supersetGroupId != null) 'supersetGroupId': supersetGroupId,
        if (exerciseNameTr != null) 'exerciseNameTr': exerciseNameTr,
        if (exerciseNameEn != null) 'exerciseNameEn': exerciseNameEn,
        if (equipment != null) 'equipment': equipment!.name,
        if (muscleGroups != null && muscleGroups!.isNotEmpty)
          'muscleGroups': muscleGroups!.map((m) => m.name).toList(growable: false),
        if (trackingMode != null) 'trackingMode': trackingMode!.name,
        if (weightEntryMode != null) 'weightEntryMode': weightEntryMode!.name,
        if (targetDurationSeconds != null)
          'targetDurationSeconds': targetDurationSeconds,
      };

  static T? _enumByName<T extends Enum>(List<T> values, Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return null;
  }

  factory WorkoutProgramExercise.fromJson(Map<String, dynamic> json) {
    final rawMuscles = json['muscleGroups'] as List<dynamic>?;
    final parsedMuscles = rawMuscles
        ?.map((m) => _enumByName(MuscleGroup.values, m))
        .whereType<MuscleGroup>()
        .toList(growable: false);
    return WorkoutProgramExercise(
      exerciseId: json['exerciseId'] as String? ?? 'ex_barbell_bench_press',
      targetSets: (json['targetSets'] as num?)?.toInt() ?? 3,
      targetRepsMin: (json['targetRepsMin'] as num?)?.toInt() ?? 8,
      targetRepsMax: (json['targetRepsMax'] as num?)?.toInt() ?? 10,
      restSeconds: (json['restSeconds'] as num?)?.toInt() ?? 90,
      targetWeightKg: (json['targetWeightKg'] as num?)?.toDouble(),
      supersetGroupId: json['supersetGroupId'] as String?,
      exerciseNameTr: json['exerciseNameTr'] as String?,
      exerciseNameEn: json['exerciseNameEn'] as String?,
      equipment: _enumByName(ExerciseEquipment.values, json['equipment']),
      muscleGroups:
          (parsedMuscles != null && parsedMuscles.isNotEmpty) ? parsedMuscles : null,
      trackingMode:
          _enumByName(ExerciseTrackingMode.values, json['trackingMode']),
      weightEntryMode:
          _enumByName(WeightEntryMode.values, json['weightEntryMode']),
      targetDurationSeconds:
          (json['targetDurationSeconds'] as num?)?.toInt(),
    );
  }
}

/// A single training day inside a structured workout program.
@immutable
class WorkoutProgramDay {
  const WorkoutProgramDay({
    required this.id,
    required this.nameTr,
    required this.nameEn,
    required this.focusTr,
    required this.focusEn,
    required this.estimatedMinutes,
    required this.exercises,
  });

  final String id;
  final String nameTr;
  final String nameEn;
  final String focusTr;
  final String focusEn;
  final int estimatedMinutes;
  final List<WorkoutProgramExercise> exercises;

  String localizedName(String lang) => lang == 'tr' ? nameTr : nameEn;
  String localizedFocus(String lang) => lang == 'tr' ? focusTr : focusEn;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameTr': nameTr,
        'nameEn': nameEn,
        'focusTr': focusTr,
        'focusEn': focusEn,
        'estimatedMinutes': estimatedMinutes,
        'exercises': exercises.map((e) => e.toJson()).toList(growable: false),
      };

  factory WorkoutProgramDay.fromJson(Map<String, dynamic> json) {
    final rawEx = json['exercises'] as List<dynamic>? ?? const [];
    return WorkoutProgramDay(
      id: json['id'] as String? ?? 'day_1',
      nameTr: json['nameTr'] as String? ?? 'Gün 1',
      nameEn: json['nameEn'] as String? ?? 'Day 1',
      focusTr: json['focusTr'] as String? ?? 'Kuvvet',
      focusEn: json['focusEn'] as String? ?? 'Strength',
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 60,
      exercises: rawEx
          .whereType<Map<String, dynamic>>()
          .map(WorkoutProgramExercise.fromJson)
          .toList(growable: false),
    );
  }
}

/// A complete workout program template (built-in or user-created).
@immutable
class WorkoutProgram {
  const WorkoutProgram({
    required this.id,
    required this.nameTr,
    required this.nameEn,
    required this.descriptionTr,
    required this.descriptionEn,
    required this.daysPerWeek,
    required this.levelTr,
    required this.levelEn,
    required this.days,
    this.isCustom = false,
  });

  final String id;
  final String nameTr;
  final String nameEn;
  final String descriptionTr;
  final String descriptionEn;
  final int daysPerWeek;
  final String levelTr;
  final String levelEn;
  final List<WorkoutProgramDay> days;
  final bool isCustom;

  String localizedName(String lang) => lang == 'tr' ? nameTr : nameEn;
  String localizedDescription(String lang) =>
      lang == 'tr' ? descriptionTr : descriptionEn;
  String localizedLevel(String lang) => lang == 'tr' ? levelTr : levelEn;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameTr': nameTr,
        'nameEn': nameEn,
        'descriptionTr': descriptionTr,
        'descriptionEn': descriptionEn,
        'daysPerWeek': daysPerWeek,
        'levelTr': levelTr,
        'levelEn': levelEn,
        'isCustom': isCustom,
        'days': days.map((d) => d.toJson()).toList(growable: false),
      };

  factory WorkoutProgram.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'] as List<dynamic>? ?? const [];
    return WorkoutProgram(
      id: json['id'] as String? ?? 'custom_prog',
      nameTr: json['nameTr'] as String? ?? 'Özel Program',
      nameEn: json['nameEn'] as String? ?? 'Custom Program',
      descriptionTr: json['descriptionTr'] as String? ?? '',
      descriptionEn: json['descriptionEn'] as String? ?? '',
      daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 3,
      levelTr: json['levelTr'] as String? ?? 'Özel',
      levelEn: json['levelEn'] as String? ?? 'Custom',
      isCustom: json['isCustom'] as bool? ?? true,
      days: rawDays
          .whereType<Map<String, dynamic>>()
          .map(WorkoutProgramDay.fromJson)
          .toList(growable: false),
    );
  }
}

/// Built-in science-backed training program templates.
abstract final class BuiltInWorkoutPrograms {
  static const List<WorkoutProgram> all = [
    // 1. 3 Günlük Full Body (Kas Koruma & Hipertrofi — Pzt / Çar / Cum)
    WorkoutProgram(
      id: 'prog_3d_full_body',
      nameTr: '3 Günlük Full Body',
      nameEn: '3-Day Full Body',
      descriptionTr:
          'Haftada 3 gün (Pzt–Çar–Cum) tüm kas gruplarını uyararak yağ yakarken kas ve kuvvet koruyan dengeli program.',
      descriptionEn:
          'Balanced 3x/week full-body split ideal for preserving muscle & strength during fat loss.',
      daysPerWeek: 3,
      levelTr: 'Tüm Seviyeler',
      levelEn: 'All Levels',
      days: [
        WorkoutProgramDay(
          id: 'fb_day_a',
          nameTr: 'Gün A',
          nameEn: 'Day A',
          focusTr: 'Squat & Üst Vücut İtiş/Çekiş',
          focusEn: 'Squat & Upper Push/Pull',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_back_squat',
              targetSets: 3,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 150,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_bench_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_lat_pulldown',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_db_lateral_raise',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_dumbbell_bicep_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_cable_tricep_pushdown',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 'fb_day_b',
          nameTr: 'Gün B',
          nameEn: 'Day B',
          focusTr: 'Arka Zincir & Üst Göğüs / Sırt',
          focusEn: 'Posterior Chain & Upper Focus',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_romanian_deadlift',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_incline_db_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_seated_cable_row',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_overhead_barbell_press',
              targetSets: 3,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_leg_extension',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_cable_crunch',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 'fb_day_c',
          nameTr: 'Gün C',
          nameEn: 'Day C',
          focusTr: 'Leg Press & Bileşik Hacim',
          focusEn: 'Leg Press & Compound Volume',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_leg_press',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_flat_db_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_row',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_lying_leg_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_face_pull',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_hammer_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
          ],
        ),
      ],
    ),

    // 2. 5x5 Güç Programı (Ağırsağlam Klasiği)
    WorkoutProgram(
      id: 'prog_5x5_strength',
      nameTr: '5×5 Güç Programı',
      nameEn: '5×5 Strength Program',
      descriptionTr:
          'Temel bileşik hareketlerde haftalık düzenli ağırlık artışına (progressive overload) odaklı klasik güç programı.',
      descriptionEn:
          'Classic linear progression strength routine focused on compound barbell lifts.',
      daysPerWeek: 3,
      levelTr: 'Başlangıç – Orta',
      levelEn: 'Beginner – Int.',
      days: [
        WorkoutProgramDay(
          id: 's55_day_a',
          nameTr: 'Antrenman A',
          nameEn: 'Workout A',
          focusTr: 'Squat • Bench Press • Barbell Row',
          focusEn: 'Squat • Bench Press • Barbell Row',
          estimatedMinutes: 60,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_back_squat',
              targetSets: 5,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 180,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_bench_press',
              targetSets: 5,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 150,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_row',
              targetSets: 5,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 120,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 's55_day_b',
          nameTr: 'Antrenman B',
          nameEn: 'Workout B',
          focusTr: 'Squat • OHP • Deadlift',
          focusEn: 'Squat • OHP • Deadlift',
          estimatedMinutes: 60,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_back_squat',
              targetSets: 5,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 180,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_overhead_barbell_press',
              targetSets: 5,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 150,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_deadlift',
              targetSets: 1,
              targetRepsMin: 5,
              targetRepsMax: 5,
              restSeconds: 180,
            ),
          ],
        ),
      ],
    ),

    // 3. Upper / Lower (4 Gün)
    WorkoutProgram(
      id: 'prog_upper_lower',
      nameTr: 'Upper / Lower (Alt–Üst)',
      nameEn: 'Upper / Lower Split',
      descriptionTr:
          'Haftada 4 gün üst ve alt vücudu yüksek hacimle ayrı günlerde çalıştıran hipertrofi düzeni.',
      descriptionEn:
          '4-day upper/lower hypertrophy split balancing heavy compounds and isolation.',
      daysPerWeek: 4,
      levelTr: 'Orta – İleri',
      levelEn: 'Int. – Adv.',
      days: [
        WorkoutProgramDay(
          id: 'ul_upper',
          nameTr: 'Üst Vücut',
          nameEn: 'Upper Body',
          focusTr: 'Göğüs • Sırt • Omuz • Kollar',
          focusEn: 'Chest • Back • Shoulders • Arms',
          estimatedMinutes: 70,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_bench_press',
              targetSets: 4,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_row',
              targetSets: 4,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_incline_db_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_lat_pulldown',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_db_lateral_raise',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_ez_bar_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_cable_tricep_pushdown',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 'ul_lower',
          nameTr: 'Alt Vücut',
          nameEn: 'Lower Body',
          focusTr: 'Ön Bacak • Arka Bacak • Kalça • Karın',
          focusEn: 'Quads • Hamstrings • Glutes • Core',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_back_squat',
              targetSets: 4,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 150,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_romanian_deadlift',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_leg_press',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_lying_leg_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_standing_calf_raise',
              targetSets: 4,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_hanging_leg_raise',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
          ],
        ),
      ],
    ),

    // 4. Push / Pull / Legs (PPL)
    WorkoutProgram(
      id: 'prog_ppl',
      nameTr: 'Push / Pull / Legs (PPL)',
      nameEn: 'Push / Pull / Legs',
      descriptionTr:
          'İtiş (Göğüs-Omuz-Triceps), Çekiş (Sırt-Biceps) ve Bacak günleriyle odaklı hipertrofi.',
      descriptionEn:
          'Dedicated Push, Pull, and Legs days for focused hypertrophy training.',
      daysPerWeek: 3,
      levelTr: 'Orta – İleri',
      levelEn: 'Int. – Adv.',
      days: [
        WorkoutProgramDay(
          id: 'ppl_push',
          nameTr: 'İtiş (Push)',
          nameEn: 'Push Day',
          focusTr: 'Göğüs • Ön/Yan Omuz • Triceps',
          focusEn: 'Chest • Shoulders • Triceps',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_bench_press',
              targetSets: 4,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_incline_db_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_seated_db_shoulder_press',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_db_lateral_raise',
              targetSets: 4,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_cable_tricep_pushdown',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_overhead_cable_tricep',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 'ppl_pull',
          nameTr: 'Çekiş (Pull)',
          nameEn: 'Pull Day',
          focusTr: 'Sırt • Arka Omuz • Biceps',
          focusEn: 'Back • Rear Delts • Biceps',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_lat_pulldown',
              targetSets: 4,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_row',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_seated_cable_row',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_face_pull',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_ez_bar_curl',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_hammer_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
          ],
        ),
        WorkoutProgramDay(
          id: 'ppl_legs',
          nameTr: 'Bacak (Legs)',
          nameEn: 'Leg Day',
          focusTr: 'Ön Bacak • Arka Bacak • Kalça • Kalf',
          focusEn: 'Quads • Hamstrings • Glutes • Calves',
          estimatedMinutes: 65,
          exercises: [
            WorkoutProgramExercise(
              exerciseId: 'ex_barbell_back_squat',
              targetSets: 4,
              targetRepsMin: 6,
              targetRepsMax: 8,
              restSeconds: 150,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_romanian_deadlift',
              targetSets: 3,
              targetRepsMin: 8,
              targetRepsMax: 10,
              restSeconds: 120,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_leg_press',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 90,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_leg_extension',
              targetSets: 3,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_lying_leg_curl',
              targetSets: 3,
              targetRepsMin: 10,
              targetRepsMax: 12,
              restSeconds: 60,
            ),
            WorkoutProgramExercise(
              exerciseId: 'ex_standing_calf_raise',
              targetSets: 4,
              targetRepsMin: 12,
              targetRepsMax: 15,
              restSeconds: 60,
            ),
          ],
        ),
      ],
    ),
  ];
}

/// Progressive overload coaching recommendation type.
enum OverloadRecommendationType {
  increaseWeight,
  addReps,
  baseline,
}

/// Structured progressive overload insight for an exercise in an active workout.
@immutable
class ProgressiveOverloadAdvice {
  const ProgressiveOverloadAdvice({
    required this.type,
    required this.messageTr,
    required this.messageEn,
    this.previousSets = const [],
    this.suggestedWeightKg,
    this.suggestedReps,
  });

  final OverloadRecommendationType type;
  final String messageTr;
  final String messageEn;
  final List<WorkoutSet> previousSets;
  final double? suggestedWeightKg;
  final int? suggestedReps;

  String localizedMessage(String lang) => lang == 'tr' ? messageTr : messageEn;
}

/// Deterministic Double-Progression engine computing next-session targets from history.
abstract final class ProgressiveOverloadAdvisor {
  static ProgressiveOverloadAdvice evaluate({
    required Exercise exercise,
    required List<WorkoutSession> completedSessions,
    int targetRepsMax = 10,
  }) {
    // Find the most recent completed session containing this exercise.
    List<WorkoutSet> lastCompletedSets = const [];
    for (final session in completedSessions) {
      if (!session.isCompleted) continue;
      for (final we in session.exercises) {
        if (we.exercise.id == exercise.id) {
          final valid = we.sets
              .where((s) => s.isCompletedAndValid)
              .toList(growable: false);
          if (valid.isNotEmpty) {
            lastCompletedSets = valid;
            break;
          }
        }
      }
      if (lastCompletedSets.isNotEmpty) break;
    }

    if (lastCompletedSets.isEmpty) {
      return const ProgressiveOverloadAdvice(
        type: OverloadRecommendationType.baseline,
        messageTr: 'İlk kayıt — kontrollü form ile başlangıç ağırlığını belirle',
        messageEn: 'First log — establish a controlled baseline weight',
      );
    }

    final bestWeight = lastCompletedSets
        .map((s) => s.weightKg)
        .reduce((a, b) => a > b ? a : b);
    final minRepsAtTop = lastCompletedSets
        .map((s) => s.reps)
        .reduce((a, b) => a < b ? a : b);
    final allHitUpperTarget =
        lastCompletedSets.every((s) => s.reps >= targetRepsMax);

    if (allHitUpperTarget && exercise.equipment != ExerciseEquipment.bodyweight) {
      final increment =
          exercise.category == ExerciseCategory.compound ? 2.5 : 1.25;
      final nextWeight = bestWeight + increment;
      final formattedNext = nextWeight % 1 == 0
          ? nextWeight.toStringAsFixed(0)
          : nextWeight.toStringAsFixed(1);
      final formattedInc =
          increment % 1 == 0 ? increment.toStringAsFixed(0) : '$increment';
      return ProgressiveOverloadAdvice(
        type: OverloadRecommendationType.increaseWeight,
        previousSets: lastCompletedSets,
        suggestedWeightKg: nextWeight,
        suggestedReps: (targetRepsMax - 2).clamp(5, targetRepsMax),
        messageTr:
            'Geçen seans ${lastCompletedSets.length}×$targetRepsMax tamamlandı → +$formattedInc kg artır ($formattedNext kg)',
        messageEn:
            'Hit ${lastCompletedSets.length}×$targetRepsMax last time → Add +$formattedInc kg ($formattedNext kg)',
      );
    }

    final nextReps = minRepsAtTop + 1;
    final formattedWeight = bestWeight % 1 == 0
        ? bestWeight.toStringAsFixed(0)
        : bestWeight.toStringAsFixed(1);
    return ProgressiveOverloadAdvice(
      type: OverloadRecommendationType.addReps,
      previousSets: lastCompletedSets,
      suggestedWeightKg: bestWeight,
      suggestedReps: nextReps,
      messageTr:
          'Aynı ağırlıkta +1 tekrar hedefle ($formattedWeight kg × $nextReps)',
      messageEn: 'Aim for +1 rep at same weight ($formattedWeight kg × $nextReps)',
    );
  }
}
