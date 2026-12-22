import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../../core/notifications/workout_live_activity_service.dart';
import '../../auth/application/auth_controller.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/domain/companion_models.dart';
import '../domain/remote_workout_repository.dart';
import '../domain/workout_calculator.dart';
import '../domain/workout_models.dart';
import '../domain/workout_program_models.dart';
import '../domain/workout_repository.dart';

/// Immutable state for the Workout Dashboard, Exercise Catalog, Active Logger, and History.
@immutable
class WorkoutDashboardState {
  const WorkoutDashboardState({
    required this.referenceDateKey,
    required this.completedSessions,
    required this.weeklySummary,
    required this.personalRecords,
    required this.catalogSearchQuery,
    this.selectedMuscleFilter,
    this.selectedEquipmentFilter,
    required this.filteredExercises,
    List<Exercise>? allExercises,
    this.activeSession,
    this.restEndTime,
  }) : allExercises = allExercises ?? filteredExercises;

  final String referenceDateKey;
  final List<WorkoutSession> completedSessions;
  final WorkoutSummary weeklySummary;
  final Map<String, PersonalRecord> personalRecords;
  final String catalogSearchQuery;
  final MuscleGroup? selectedMuscleFilter;
  final ExerciseEquipment? selectedEquipmentFilter;
  final List<Exercise> filteredExercises;
  /// Unfiltered catalog snapshot kept separate from [filteredExercises] so
  /// program exercise resolution never breaks when search/filter chips are active.
  final List<Exercise> allExercises;
  final WorkoutSession? activeSession;
  final DateTime? restEndTime;

  bool get isResting =>
      restEndTime != null && restEndTime!.isAfter(DateTime.now());

  List<WorkoutSession> get todayCompletedSessions => completedSessions
      .where((session) => session.dateKey == referenceDateKey)
      .toList(growable: false);

  WorkoutSummary get todaySummary =>
      WorkoutCalculator.calculateWorkoutSummary(todayCompletedSessions);

  WorkoutDashboardState copyWith({
    String? referenceDateKey,
    List<WorkoutSession>? completedSessions,
    WorkoutSummary? weeklySummary,
    Map<String, PersonalRecord>? personalRecords,
    String? catalogSearchQuery,
    MuscleGroup? selectedMuscleFilter,
    bool clearMuscleFilter = false,
    ExerciseEquipment? selectedEquipmentFilter,
    bool clearEquipmentFilter = false,
    List<Exercise>? filteredExercises,
    List<Exercise>? allExercises,
    WorkoutSession? activeSession,
    bool clearActiveSession = false,
    DateTime? restEndTime,
    bool clearRestEndTime = false,
  }) {
    return WorkoutDashboardState(
      referenceDateKey: referenceDateKey ?? this.referenceDateKey,
      completedSessions: completedSessions ?? this.completedSessions,
      weeklySummary: weeklySummary ?? this.weeklySummary,
      personalRecords: personalRecords ?? this.personalRecords,
      catalogSearchQuery: catalogSearchQuery ?? this.catalogSearchQuery,
      selectedMuscleFilter: clearMuscleFilter
          ? null
          : (selectedMuscleFilter ?? this.selectedMuscleFilter),
      selectedEquipmentFilter: clearEquipmentFilter
          ? null
          : (selectedEquipmentFilter ?? this.selectedEquipmentFilter),
      filteredExercises: filteredExercises ?? this.filteredExercises,
      allExercises: allExercises ?? this.allExercises,
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
      restEndTime:
          clearRestEndTime ? null : (restEndTime ?? this.restEndTime),
    );
  }
}

/// Controller coordinating exercise catalog filtering, workout session logging,
/// deterministic statistics, personal records, and Kibo contextual reactions.
class WorkoutController extends StateNotifier<WorkoutDashboardState> {
  WorkoutController({
    required WorkoutRepository repository,
    required KiboCompanionController companionController,
    LocalNotificationServicePort? notificationService,
    WorkoutLiveActivityPort? liveActivityService,
    String referenceDateKey = defaultReferenceDateKey,
  }) : _workoutRepository = repository,
       _kiboCompanion = companionController,
       _notifService = notificationService,
       _liveService = liveActivityService,
       super(_buildInitialState(repository, referenceDateKey)) {
    _notifService?.setWorkoutActionHandler(_handleLockScreenAction);
    _liveService?.setActionHandler(_handleLockScreenAction);
  }

  final WorkoutRepository _workoutRepository;
  final KiboCompanionController _kiboCompanion;
  final LocalNotificationServicePort? _notifService;
  final WorkoutLiveActivityPort? _liveService;
  int _idCounter = 200;

  static const int defaultRestSeconds = 90;

  void _handleLockScreenAction(String actionId) {
    if (!mounted) return;
    switch (actionId) {
      case DeviceLocalNotificationService.actionCompleteSet:
        completeNextActiveSet();
      case DeviceLocalNotificationService.actionNextExercise:
        skipToNextActiveExercise();
      case WorkoutLiveActivityPort.actionRestStart:
        startRestTimer(seconds: _activeExerciseRestSeconds());
      case WorkoutLiveActivityPort.actionRestAdd30:
        extendRestTimer(30);
      case WorkoutLiveActivityPort.actionRestSkip:
        skipRestTimer();
    }
  }

  /// Drains and replays any iOS Lock Screen Live Activity actions tapped while
  /// the Flutter engine was suspended, then refreshes the panel.
  Future<void> syncPendingLockScreenActions() async {
    final live = _liveService;
    if (live == null || !mounted) return;
    final pending = await live.consumePendingActions();
    if (!mounted) return;
    for (final actionId in pending) {
      _handleLockScreenAction(actionId);
    }
    if (state.activeSession != null && pending.isEmpty) {
      _syncLockScreenPanel();
    }
  }

  @override
  void dispose() {
    _notifService?.setWorkoutActionHandler(null);
    _liveService?.setActionHandler(null);
    super.dispose();
  }

  static const String defaultReferenceDateKey = '2026-04-06';

  String _nextId(String prefix) {
    _idCounter += 1;
    return '${prefix}_$_idCounter';
  }

  static WorkoutDashboardState _buildInitialState(
    WorkoutRepository repository,
    String referenceDateKey,
  ) {
    List<WorkoutSession> sessions;
    List<Exercise> exercises;
    WorkoutSession? active;

    if (repository is LocalDevelopmentWorkoutRepository) {
      sessions = repository.getCompletedSessionsSync();
      exercises = repository.getAllExercisesSync();
      active = repository.getActiveSessionSync();
    } else {
      sessions = const [];
      exercises = const [];
      active = null;
    }

    return WorkoutDashboardState(
      referenceDateKey: referenceDateKey,
      completedSessions: sessions,
      weeklySummary: WorkoutCalculator.calculateWorkoutSummary(sessions),
      personalRecords: WorkoutCalculator.calculatePersonalRecords(sessions),
      catalogSearchQuery: '',
      filteredExercises: exercises,
      allExercises: exercises,
      activeSession: active,
    );
  }

  int _activeExerciseRestSeconds() {
    final session = state.activeSession;
    if (session == null) return defaultRestSeconds;
    for (final we in session.exercises) {
      if (we.sets.any((s) => !s.isCompleted)) {
        return we.effectiveRestSeconds;
      }
    }
    return defaultRestSeconds;
  }

  Future<void> _saveActiveSession(WorkoutSession? session) async {
    try {
      await _workoutRepository.saveActiveSession(session);
    } catch (_) {}
  }

  Future<void> updateCatalogFilter({
    String? query,
    MuscleGroup? muscleGroup,
    bool clearMuscleGroup = false,
    ExerciseEquipment? equipment,
    bool clearEquipment = false,
  }) async {
    final nextQuery = query ?? state.catalogSearchQuery;
    final nextMuscle = clearMuscleGroup
        ? null
        : (muscleGroup ?? state.selectedMuscleFilter);
    final nextEquipment = clearEquipment
        ? null
        : (equipment ?? state.selectedEquipmentFilter);

    state = state.copyWith(
      catalogSearchQuery: nextQuery,
      selectedMuscleFilter: nextMuscle,
      clearMuscleFilter: clearMuscleGroup,
      selectedEquipmentFilter: nextEquipment,
      clearEquipmentFilter: clearEquipment,
    );

    try {
      final results = await _workoutRepository.searchAndFilterExercises(
        query: nextQuery,
        muscleGroup: nextMuscle,
        equipment: nextEquipment,
      );
      if (mounted) {
        state = state.copyWith(filteredExercises: results);
      }
    } catch (_) {}
  }

  /// Starts a new active workout session or resumes the existing active session.
  WorkoutSession startOrResumeWorkoutSession({
    String titleEn = 'Custom Strength Session',
    String titleTr = 'Özel Kuvvet Antrenmanı',
  }) {
    final existing = state.activeSession;
    if (existing != null) {
      _syncLockScreenPanel();
      return existing;
    }

    final repo = _workoutRepository;
    Exercise? initialExercise;
    if (state.filteredExercises.isNotEmpty) {
      initialExercise = state.filteredExercises.first;
    } else if (repo is LocalDevelopmentWorkoutRepository &&
        repo.getAllExercisesSync().isNotEmpty) {
      initialExercise = repo.getAllExercisesSync().first;
    } else if (LocalDevelopmentWorkoutRepository.devExerciseCatalog.isNotEmpty) {
      initialExercise =
          LocalDevelopmentWorkoutRepository.devExerciseCatalog.first;
    }

    final newSession = WorkoutSession(
      id: _nextId('session'),
      dateKey: state.referenceDateKey,
      titleEn: titleEn,
      titleTr: titleTr,
      startTime: DateTime.utc(2026, 4, 6, 19, 0),
      durationMinutes: 45,
      isCompleted: false,
      exercises: initialExercise != null
          ? [
              WorkoutExercise(
                id: _nextId('we'),
                exercise: initialExercise,
                sets: [
                  WorkoutSet(
                    id: _nextId('set'),
                    setNumber: 1,
                    weightKg: 28.0,
                    reps: 10,
                    rpe: 8.0,
                    isCompleted: false,
                  ),
                ],
              ),
            ]
          : const [],
    );

    _saveActiveSession(newSession);
    state = state.copyWith(activeSession: newSession, clearRestEndTime: true);
    _syncLockScreenPanel();
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutStarted,
    );
    return newSession;
  }

  /// Starts a structured workout session pre-populated from a [WorkoutProgramDay],
  /// automatically pulling each exercise's previous weight/reps from history so
  /// Progressive Overload coaching is immediately visible.
  WorkoutSession startWorkoutFromProgramDay({
    required WorkoutProgram program,
    required WorkoutProgramDay day,
  }) {
    final plannedExercises = <WorkoutExercise>[];

    for (final slot in day.exercises) {
      final ex = WorkoutExerciseResolver.resolveSlot(
        slot,
        allExercises: state.allExercises,
      );

      final advice = ProgressiveOverloadAdvisor.evaluate(
        exercise: ex,
        completedSessions: state.completedSessions,
        targetRepsMax: slot.targetRepsMax,
      );
      final mode = slot.trackingMode ?? ex.resolvedTrackingMode;
      final defaultWeight = slot.targetWeightKg ??
          advice.suggestedWeightKg ??
          (mode == ExerciseTrackingMode.bodyweight ||
                  mode == ExerciseTrackingMode.timedIsometric ||
                  mode == ExerciseTrackingMode.cardio
              ? 0.0
              : (mode == ExerciseTrackingMode.dumbbellPerHand ? 10.0 : 20.0));
      final defaultReps = mode == ExerciseTrackingMode.cardio
          ? 1
          : (advice.suggestedReps ?? slot.targetRepsMin);
      final entryMode = slot.weightEntryMode ??
          (mode == ExerciseTrackingMode.dumbbellPerHand
              ? WeightEntryMode.perHand
              : WeightEntryMode.total);
      final defaultDurationSeconds = mode == ExerciseTrackingMode.cardio
          ? (slot.targetDurationSeconds ?? 1800)
          : (mode == ExerciseTrackingMode.timedIsometric
              ? (slot.targetDurationSeconds ?? 45)
              : null);

      final sets = <WorkoutSet>[
        for (var i = 0; i < slot.targetSets; i++)
          WorkoutSet(
            id: _nextId('set'),
            setNumber: i + 1,
            weightKg: defaultWeight,
            reps: defaultReps,
            rpe: mode == ExerciseTrackingMode.cardio ? null : 8.0,
            isCompleted: false,
            weightEntryMode: entryMode,
            durationSeconds: defaultDurationSeconds,
          ),
      ];

      plannedExercises.add(
        WorkoutExercise(
          id: _nextId('we'),
          exercise: ex,
          sets: sets,
          supersetGroupId: slot.supersetGroupId,
          restSeconds: slot.restSeconds,
          weightEntryMode: entryMode,
        ),
      );
    }

    final now = DateTime.now();
    final sessionDateKey = _workoutRepository is LocalDevelopmentWorkoutRepository
        ? state.referenceDateKey
        : '${now.year.toString().padLeft(4, '0')}-'
            '${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}';

    final newSession = WorkoutSession(
      id: _nextId('session'),
      dateKey: sessionDateKey,
      titleEn: '${program.nameEn} — ${day.nameEn}',
      titleTr: '${program.nameTr} — ${day.nameTr}',
      startTime: now.toUtc(),
      durationMinutes: day.estimatedMinutes,
      isCompleted: false,
      exercises: plannedExercises,
    );

    _saveActiveSession(newSession);
    state = state.copyWith(activeSession: newSession, clearRestEndTime: true);
    _syncLockScreenPanel();
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutStarted,
    );
    return newSession;
  }

  void addExerciseToActiveSession(Exercise exercise) {
    final session = state.activeSession;
    if (session == null) return;

    final mode = exercise.resolvedTrackingMode;
    final entryMode = mode == ExerciseTrackingMode.dumbbellPerHand
        ? WeightEntryMode.perHand
        : WeightEntryMode.total;
    final newWorkoutExercise = WorkoutExercise(
      id: _nextId('we'),
      exercise: exercise,
      restSeconds: exercise.defaultRestSeconds,
      weightEntryMode: entryMode,
      sets: [
        WorkoutSet(
          id: _nextId('set'),
          setNumber: 1,
          weightKg: mode == ExerciseTrackingMode.bodyweight ||
                  mode == ExerciseTrackingMode.timedIsometric ||
                  mode == ExerciseTrackingMode.cardio
              ? 0.0
              : (mode == ExerciseTrackingMode.dumbbellPerHand ? 10.0 : 20.0),
          reps: mode == ExerciseTrackingMode.cardio ? 1 : 10,
          rpe: mode == ExerciseTrackingMode.cardio ? null : 7.5,
          isCompleted: false,
          weightEntryMode: entryMode,
          durationSeconds: mode == ExerciseTrackingMode.cardio
              ? 1800
              : (mode == ExerciseTrackingMode.timedIsometric ? 45 : null),
        ),
      ],
    );

    final updatedSession = session.copyWith(
      exercises: [...session.exercises, newWorkoutExercise],
    );
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _syncLockScreenPanel();
  }

  /// Adds an exercise with explicit set/rep/weight details to today's active
  /// workout session (automatically creating a session if none is active).
  /// Used by Kibo interactive workout action cards.
  void logExerciseWithSets({
    required Exercise exercise,
    required int setsCount,
    required int reps,
    required double weightKg,
    bool markCompleted = true,
  }) {
    var session = state.activeSession;
    if (session == null) {
      final now = DateTime.now();
      final dateKey = _workoutRepository is LocalDevelopmentWorkoutRepository
          ? state.referenceDateKey
          : '${now.year.toString().padLeft(4, '0')}-'
              '${now.month.toString().padLeft(2, '0')}-'
              '${now.day.toString().padLeft(2, '0')}';
      session = WorkoutSession(
        id: _nextId('session'),
        dateKey: dateKey,
        titleEn: 'Daily Workout',
        titleTr: 'Günlük Antrenman',
        startTime: now.toUtc(),
        durationMinutes: 45,
        isCompleted: false,
        exercises: const [],
      );
    }

    final sets = <WorkoutSet>[
      for (var i = 0; i < setsCount.clamp(1, 12); i++)
        WorkoutSet(
          id: _nextId('set'),
          setNumber: i + 1,
          weightKg: weightKg,
          reps: reps.clamp(1, 100),
          rpe: 8.0,
          isCompleted: markCompleted,
        ),
    ];

    final existingIdx =
        session.exercises.indexWhere((we) => we.exercise.id == exercise.id);
    final updatedExercises = List<WorkoutExercise>.from(session.exercises);
    if (existingIdx >= 0) {
      updatedExercises[existingIdx] = updatedExercises[existingIdx].copyWith(
        sets: sets,
      );
    } else {
      updatedExercises.add(
        WorkoutExercise(
          id: _nextId('we'),
          exercise: exercise,
          sets: sets,
        ),
      );
    }

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _kiboCompanion.triggerContextualReaction(
      markCompleted
          ? KiboContextualReaction.workoutSetCompleted
          : KiboContextualReaction.workoutStarted,
    );
  }

  void removeExerciseFromActiveSession(String workoutExerciseId) {
    final session = state.activeSession;
    if (session == null) return;

    final updatedSession = session.copyWith(
      exercises: session.exercises
          .where((item) => item.id != workoutExerciseId)
          .toList(growable: false),
    );
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _syncLockScreenPanel();
  }

  void moveExerciseInActiveSession({
    required String workoutExerciseId,
    required int direction,
  }) {
    final session = state.activeSession;
    if (session == null) return;

    final list = List<WorkoutExercise>.from(session.exercises);
    final currentIndex =
        list.indexWhere((item) => item.id == workoutExerciseId);
    if (currentIndex < 0) return;

    final targetIndex = currentIndex + direction;
    if (targetIndex < 0 || targetIndex >= list.length) return;

    final moved = list.removeAt(currentIndex);
    list.insert(targetIndex, moved);

    final updatedSession = session.copyWith(exercises: list);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
  }

  /// Adds a new uncompleted set to an exercise after validating weight, reps, and RPE.
  bool addSetToExercise({
    required String workoutExerciseId,
    required double weightKg,
    required int reps,
    double? rpe,
    String? notes,
    WorkoutSetType setType = WorkoutSetType.normal,
    WeightEntryMode? weightEntryMode,
    int? durationSeconds,
    double? distanceKm,
    double? inclinePercent,
    double? speedKmh,
    double? estimatedCaloriesKcal,
    bool isAssisted = false,
  }) {
    final session = state.activeSession;
    if (session == null) return false;
    final hasDuration = durationSeconds != null && durationSeconds > 0;
    if (!WorkoutCalculator.isValidWeightKg(weightKg) ||
        (!WorkoutCalculator.isValidReps(reps) && !(hasDuration && reps >= 0)) ||
        !WorkoutCalculator.isValidRpe(rpe)) {
      return false;
    }

    final updatedExercises = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      final nextNumber = workoutExercise.sets.length + 1;
      final newSet = WorkoutSet(
        id: _nextId('set'),
        setNumber: nextNumber,
        weightKg: weightKg,
        reps: reps,
        rpe: rpe,
        isCompleted: false,
        notes: notes,
        setType: setType,
        weightEntryMode: weightEntryMode ?? workoutExercise.effectiveWeightEntryMode,
        durationSeconds: durationSeconds,
        distanceKm: distanceKm,
        inclinePercent: inclinePercent,
        speedKmh: speedKmh,
        estimatedCaloriesKcal: estimatedCaloriesKcal,
        isAssisted: isAssisted,
      );
      return workoutExercise.copyWith(sets: [...workoutExercise.sets, newSet]);
    }).toList(growable: false);

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    return true;
  }

  /// Updates an existing set's weight, reps, RPE, or notes after validating inputs.
  bool updateSetInExercise({
    required String workoutExerciseId,
    required String setId,
    required double weightKg,
    required int reps,
    double? rpe,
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
    final session = state.activeSession;
    if (session == null) return false;
    final hasDuration = durationSeconds != null && durationSeconds > 0;
    if (!WorkoutCalculator.isValidWeightKg(weightKg) ||
        (!WorkoutCalculator.isValidReps(reps) && !(hasDuration && reps >= 0)) ||
        !WorkoutCalculator.isValidRpe(rpe)) {
      return false;
    }

    final updatedExercises = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      final updatedSets = workoutExercise.sets.map((s) {
        if (s.id != setId) return s;
        return s.copyWith(
          weightKg: weightKg,
          reps: reps,
          rpe: rpe,
          clearRpe: rpe == null,
          notes: notes,
          setType: setType ?? s.setType,
          weightEntryMode: weightEntryMode ?? s.weightEntryMode,
          durationSeconds: durationSeconds ?? s.durationSeconds,
          distanceKm: distanceKm ?? s.distanceKm,
          inclinePercent: inclinePercent ?? s.inclinePercent,
          speedKmh: speedKmh ?? s.speedKmh,
          estimatedCaloriesKcal:
              estimatedCaloriesKcal ?? s.estimatedCaloriesKcal,
          isAssisted: isAssisted ?? s.isAssisted,
        );
      }).toList(growable: false);
      return workoutExercise.copyWith(sets: updatedSets);
    }).toList(growable: false);

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    return true;
  }

  /// Updates the per-exercise rest timer duration (synced to Lock Screen).
  void setExerciseRestSeconds({
    required String workoutExerciseId,
    required int restSeconds,
  }) {
    final session = state.activeSession;
    if (session == null) return;
    final clamped = restSeconds.clamp(15, 600);
    final updatedExercises = session.exercises
        .map((we) => we.id == workoutExerciseId
            ? we.copyWith(restSeconds: clamped)
            : we)
        .toList(growable: false);
    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
  }

  /// Toggles Tek El (`perHand`) vs Toplam (`total`) weight mode for an exercise.
  void setExerciseWeightEntryMode({
    required String workoutExerciseId,
    required WeightEntryMode mode,
  }) {
    final session = state.activeSession;
    if (session == null) return;
    final updatedExercises = session.exercises.map((we) {
      if (we.id != workoutExerciseId) return we;
      return we.copyWith(
        weightEntryMode: mode,
        sets: we.sets
            .map((s) => s.copyWith(weightEntryMode: mode))
            .toList(growable: false),
      );
    }).toList(growable: false);
    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _syncLockScreenPanel();
  }

  /// Toggles a set's completion status. Never marks invalid sets as completed.
  void toggleSetCompletion({
    required String workoutExerciseId,
    required String setId,
  }) {
    final session = state.activeSession;
    if (session == null) return;

    WorkoutSet? toggledSet;
    Exercise? parentExercise;
    int toggledRestSeconds = defaultRestSeconds;
    String? supersetGroupId;

    final firstPass = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      parentExercise = workoutExercise.exercise;
      toggledRestSeconds = workoutExercise.effectiveRestSeconds;
      supersetGroupId = workoutExercise.supersetGroupId;
      final updatedSets = workoutExercise.sets.map((s) {
        if (s.id != setId) return s;
        if (!s.isCompleted && !s.isValid) {
          return s;
        }
        final nextSet = s.copyWith(isCompleted: !s.isCompleted);
        toggledSet = nextSet;
        return nextSet;
      }).toList(growable: false);
      return workoutExercise.copyWith(sets: updatedSets);
    }).toList(growable: false);

    // If this exercise is part of a Superset, sync the matching setNumber
    // across its paired superset partner so both count as 1 combined set.
    final updatedExercises = (toggledSet != null &&
            supersetGroupId != null &&
            supersetGroupId!.isNotEmpty)
        ? firstPass.map((we) {
            if (we.id == workoutExerciseId ||
                we.supersetGroupId != supersetGroupId) {
              return we;
            }
            final syncedSets = we.sets.map((s) {
              if (s.setNumber != toggledSet!.setNumber) return s;
              if (toggledSet!.isCompleted && !s.isValid) return s;
              return s.copyWith(isCompleted: toggledSet!.isCompleted);
            }).toList(growable: false);
            return we.copyWith(sets: syncedSets);
          }).toList(growable: false)
        : firstPass;

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    final hasRemainingSets = updatedSession.exercises.any(
      (we) => we.sets.any((s) => !s.isCompleted),
    );
    final nextRestEnd = (toggledSet != null &&
            toggledSet!.isCompleted &&
            hasRemainingSets)
        ? DateTime.now().add(Duration(seconds: toggledRestSeconds))
        : null;
    state = state.copyWith(
      activeSession: updatedSession,
      restEndTime: nextRestEnd,
      clearRestEndTime: nextRestEnd == null,
    );
    _syncLockScreenPanel();

    if (toggledSet != null &&
        toggledSet!.isCompleted &&
        parentExercise != null) {
      final existingPr = state.personalRecords[parentExercise!.id];
      final isNewPr = existingPr == null ||
          toggledSet!.weightKg > existingPr.maxWeightKg ||
          toggledSet!.volumeKg > existingPr.maxSetVolumeKg;
      if (isNewPr && toggledSet!.weightKg > 0) {
        _kiboCompanion.triggerContextualReaction(
          KiboContextualReaction.personalRecordAchieved,
        );
      } else {
        _kiboCompanion.triggerContextualReaction(
          KiboContextualReaction.workoutSetCompleted,
        );
      }
    }
  }

  void deleteSetFromExercise({
    required String workoutExerciseId,
    required String setId,
  }) {
    final session = state.activeSession;
    if (session == null) return;

    final updatedExercises = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      final remaining = workoutExercise.sets
          .where((s) => s.id != setId)
          .toList();
      final renumbered = <WorkoutSet>[
        for (var i = 0; i < remaining.length; i++)
          remaining[i].copyWith(setNumber: i + 1),
      ];
      return workoutExercise.copyWith(sets: renumbered);
    }).toList(growable: false);

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _syncLockScreenPanel();
  }

  bool updateActiveSessionDetails({
    required int durationMinutes,
    String? notes,
  }) {
    final session = state.activeSession;
    if (session == null ||
        !WorkoutCalculator.isValidDurationMinutes(durationMinutes)) {
      return false;
    }
    final updatedSession = session.copyWith(
      durationMinutes: durationMinutes,
      notes: notes,
    );
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    return true;
  }

  void triggerRestBetweenSets({int seconds = defaultRestSeconds}) {
    startRestTimer(seconds: seconds);
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutRestingBetweenSets,
    );
  }

  /// Starts (or resets) the active workout rest countdown and updates the Lock Screen panel.
  void startRestTimer({int seconds = defaultRestSeconds}) {
    if (state.activeSession == null) return;
    final clamped = seconds.clamp(15, 600);
    state = state.copyWith(
      restEndTime: DateTime.now().add(Duration(seconds: clamped)),
    );
    _syncLockScreenPanel();
  }

  /// Extends the active rest countdown by [extraSeconds] (or starts one if inactive).
  void extendRestTimer(int extraSeconds) {
    if (state.activeSession == null) return;
    final now = DateTime.now();
    final base = (state.restEndTime != null && state.restEndTime!.isAfter(now))
        ? state.restEndTime!
        : now;
    state = state.copyWith(
      restEndTime: base.add(Duration(seconds: extraSeconds.clamp(10, 300))),
    );
    _syncLockScreenPanel();
  }

  /// Clears the active rest countdown and returns the Lock Screen panel to lifting mode.
  void skipRestTimer() {
    if (state.restEndTime == null) return;
    state = state.copyWith(clearRestEndTime: true);
    _syncLockScreenPanel();
  }

  /// Finishes the active workout session, records it in history, recalculates
  /// deterministic summaries and personal records, and triggers Kibo's reaction.
  Future<bool> finishActiveWorkout({
    int? durationMinutesOverride,
    String? notesOverride,
  }) async {
    final session = state.activeSession;
    if (session == null) return false;

    final duration = durationMinutesOverride ?? session.durationMinutes;
    if (!WorkoutCalculator.isValidDurationMinutes(duration)) {
      return false;
    }

    final previousPrs = state.personalRecords;
    final finalized = session.copyWith(
      endTime: session.startTime.add(Duration(minutes: duration)),
      durationMinutes: duration,
      notes: notesOverride ?? session.notes,
      healthDeduplicationId: session.containsCardio
          ? (session.healthDeduplicationId ?? 'calori_cardio_${session.id}')
          : session.healthDeduplicationId,
      isCompleted: true,
    );

    try {
      final nextSessions =
          await _workoutRepository.completeAndRecordSession(finalized);
      if (!mounted) return true;

      final nextSummary =
          WorkoutCalculator.calculateWorkoutSummary(nextSessions);
      final nextPrs = WorkoutCalculator.calculatePersonalRecords(nextSessions);

      var achievedNewPr = false;
      for (final entry in nextPrs.entries) {
        final oldPr = previousPrs[entry.key];
        if (oldPr == null ||
            entry.value.maxWeightKg > oldPr.maxWeightKg ||
            entry.value.maxSetVolumeKg > oldPr.maxSetVolumeKg) {
          achievedNewPr = true;
          break;
        }
      }

      _saveActiveSession(null);
      _notifService?.cancelActiveWorkoutLockPanel();
      if (_liveService != null) {
        unawaited(_liveService.end());
      }
      state = state.copyWith(
        completedSessions: nextSessions,
        weeklySummary: nextSummary,
        personalRecords: nextPrs,
        clearActiveSession: true,
        clearRestEndTime: true,
      );

      _kiboCompanion.triggerContextualReaction(
        achievedNewPr
            ? KiboContextualReaction.personalRecordAchieved
            : KiboContextualReaction.workoutCompleted,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Pairs or unlinks an exercise with the immediately following exercise as a
  /// Superset (⚡ Süper Set) so completing 1 set marks both exercises together.
  void toggleSupersetWithNext(String workoutExerciseId) {
    final session = state.activeSession;
    if (session == null) return;
    final idx =
        session.exercises.indexWhere((e) => e.id == workoutExerciseId);
    if (idx < 0 || idx + 1 >= session.exercises.length) return;

    final updated = List<WorkoutExercise>.from(session.exercises);
    final current = updated[idx];
    final next = updated[idx + 1];

    if (current.supersetGroupId != null &&
        current.supersetGroupId == next.supersetGroupId) {
      updated[idx] = current.copyWith(clearSupersetGroup: true);
      updated[idx + 1] = next.copyWith(clearSupersetGroup: true);
    } else {
      final groupId = _nextId('ss');
      updated[idx] = current.copyWith(supersetGroupId: groupId);
      updated[idx + 1] = next.copyWith(supersetGroupId: groupId);
    }

    final updatedSession = session.copyWith(exercises: updated);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    _syncLockScreenPanel();
  }

  /// Marks the next incomplete set in the active workout as completed
  /// (including any paired superset partner), automatically advancing to the
  /// next exercise when all sets of the current one are done, and updates
  /// the Lock Screen interactive panel.
  bool completeNextActiveSet() {
    final session = state.activeSession;
    if (session == null || session.exercises.isEmpty) return false;

    for (final we in session.exercises) {
      for (final s in we.sets) {
        if (!s.isCompleted && s.isValid) {
          toggleSetCompletion(workoutExerciseId: we.id, setId: s.id);
          return true;
        }
      }
    }
    _syncLockScreenPanel();
    return false;
  }

  /// Skips remaining incomplete sets on the current active exercise (or
  /// superset pair) by marking them completed so the Lock Screen panel advances
  /// directly to the next exercise.
  bool skipToNextActiveExercise() {
    final session = state.activeSession;
    if (session == null || session.exercises.isEmpty) return false;

    WorkoutExercise? current;
    for (final we in session.exercises) {
      if (we.sets.any((s) => !s.isCompleted)) {
        current = we;
        break;
      }
    }
    if (current == null) return false;

    final groupId = current.supersetGroupId;
    final updatedExercises = session.exercises.map((we) {
      final matches = we.id == current!.id ||
          (groupId != null && we.supersetGroupId == groupId);
      if (!matches) return we;
      return we.copyWith(
        sets: we.sets
            .map((s) => s.isValid ? s.copyWith(isCompleted: true) : s)
            .toList(growable: false),
      );
    }).toList(growable: false);

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession, clearRestEndTime: true);
    _syncLockScreenPanel();
    return true;
  }

  /// Syncs the current active workout exercise / superset, rest timer, & set
  /// progress to the native iOS Live Activity (Lock Screen + Dynamic Island),
  /// falling back to the interactive local notification panel when unavailable.
  void _syncLockScreenPanel({String languageCode = 'tr'}) {
    final svc = _notifService;
    final live = _liveService;
    if (svc == null && live == null) return;

    final session = state.activeSession;
    if (session == null || session.exercises.isEmpty) {
      svc?.cancelActiveWorkoutLockPanel();
      if (live != null) {
        unawaited(live.end());
      }
      return;
    }

    var plannedSetsTotal = 0;
    var completedSetsTotal = 0;
    WorkoutExercise? activeEx;
    WorkoutSet? nextSet;
    for (final we in session.exercises) {
      plannedSetsTotal += we.sets.length;
      for (final s in we.sets) {
        if (s.isCompleted) {
          completedSetsTotal += 1;
        } else if (activeEx == null) {
          activeEx = we;
          nextSet = s;
        }
      }
    }

    final isTr = languageCode.toLowerCase().startsWith('tr');
    final isFinished = activeEx == null || nextSet == null;
    final workoutTitle = isTr ? session.titleTr : session.titleEn;

    late final String exTitle;
    late final String detailText;
    late final bool isSuperset;
    late final int currentSetNum;
    late final int totalSets;

    if (isFinished) {
      exTitle = isTr
          ? 'CALORI • Antrenman Tamamlandı 🎉'
          : 'CALORI • Workout Complete 🎉';
      detailText = isTr
          ? 'Tüm setler bitti! Kaydetmek için uygulamayı aç.'
          : 'All sets done! Open CALORI to save your session.';
      isSuperset = false;
      currentSetNum = plannedSetsTotal > 0 ? plannedSetsTotal : 1;
      totalSets = plannedSetsTotal > 0 ? plannedSetsTotal : 1;
    } else {
      final groupId = activeEx.supersetGroupId;
      final paired = groupId != null
          ? session.exercises
              .where((e) => e.supersetGroupId == groupId)
              .toList(growable: false)
          : <WorkoutExercise>[activeEx];
      isSuperset = paired.length >= 2;
      exTitle = isSuperset
          ? paired.map((e) => e.exercise.localizedName(languageCode)).join(' + ')
          : activeEx.exercise.localizedName(languageCode);

      totalSets = activeEx.sets.length;
      currentSetNum = nextSet.setNumber;
      final trackingMode = activeEx.exercise.resolvedTrackingMode;
      if (trackingMode == ExerciseTrackingMode.cardio) {
        final mins = ((nextSet.durationSeconds ?? 1800) / 60).round();
        final distStr = nextSet.distanceKm != null && nextSet.distanceKm! > 0
            ? ' • ${nextSet.distanceKm!.toStringAsFixed(1)} km'
            : '';
        detailText = isTr
            ? '$mins dk$distStr • Kardiyo'
            : '$mins min$distStr • Cardio';
      } else if (trackingMode == ExerciseTrackingMode.timedIsometric) {
        final secs = nextSet.durationSeconds ?? 45;
        detailText = isTr ? '$secs sn süre' : '${secs}s hold';
      } else {
        final unitSuffix =
            nextSet.weightEntryMode == WeightEntryMode.perHand
                ? (isTr ? ' kg/el × ' : ' kg/hand × ')
                : ' kg × ';
        final weightStr = nextSet.weightKg > 0
            ? '${nextSet.weightKg.toStringAsFixed(nextSet.weightKg % 1 == 0 ? 0 : 1)}$unitSuffix'
            : '';
        detailText = isTr
            ? '$weightStr${nextSet.reps} tekrar'
            : '$weightStr${nextSet.reps} reps';
      }
    }

    final restEnd = (!isFinished && state.isResting) ? state.restEndTime : null;
    final livePayload = WorkoutLiveActivityState(
      sessionId: session.id,
      workoutTitle: workoutTitle,
      startedAt: session.startTime,
      exerciseTitle: exTitle,
      detailText: detailText,
      isSuperset: isSuperset,
      currentSet: currentSetNum,
      totalSets: totalSets,
      completedSetsTotal: completedSetsTotal,
      plannedSetsTotal: plannedSetsTotal > 0 ? plannedSetsTotal : 1,
      isResting: restEnd != null,
      restEndTime: restEnd,
      isFinished: isFinished,
      languageCode: languageCode,
    );

    if (live != null) {
      unawaited(
        live.startOrUpdate(livePayload).then((started) {
          if (started) {
            svc?.cancelActiveWorkoutLockPanel();
            return;
          }
          _showFallbackNotificationPanel(
            svc: svc,
            exTitle: isSuperset ? '⚡ $exTitle' : exTitle,
            detailText: isFinished
                ? detailText
                : 'Set $currentSetNum/$totalSets • $detailText',
            languageCode: languageCode,
            isSuperset: isSuperset,
            currentSet: currentSetNum,
            totalSets: totalSets,
          );
        }),
      );
      return;
    }

    _showFallbackNotificationPanel(
      svc: svc,
      exTitle: isSuperset ? '⚡ $exTitle' : exTitle,
      detailText: isFinished
          ? detailText
          : 'Set $currentSetNum/$totalSets • $detailText',
      languageCode: languageCode,
      isSuperset: isSuperset,
      currentSet: currentSetNum,
      totalSets: totalSets,
    );
  }

  void _showFallbackNotificationPanel({
    required LocalNotificationServicePort? svc,
    required String exTitle,
    required String detailText,
    required String languageCode,
    required bool isSuperset,
    required int currentSet,
    required int totalSets,
  }) {
    if (svc == null) return;
    svc.showActiveWorkoutLockPanel(
      title: exTitle,
      body: detailText,
      languageCode: languageCode,
      isSuperset: isSuperset,
      currentSet: currentSet,
      totalSets: totalSets,
    );
  }

  /// Discards the active workout session without saving it to history.
  void discardActiveWorkout() {
    _saveActiveSession(null);
    _notifService?.cancelActiveWorkoutLockPanel();
    if (_liveService != null) {
      unawaited(_liveService.end());
    }
    state = state.copyWith(clearActiveSession: true, clearRestEndTime: true);
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutDiscarded,
    );
  }

  /// Toggles between populated sample workout history and an empty history state
  /// so empty states can be inspected and tested.
  Future<void> toggleSampleHistory() async {
    try {
      final nextSessions = state.completedSessions.isEmpty
          ? await _workoutRepository.restoreSampleHistory()
          : await _workoutRepository.clearHistory();
      if (!mounted) return;
      state = state.copyWith(
        completedSessions: nextSessions,
        weeklySummary: WorkoutCalculator.calculateWorkoutSummary(nextSessions),
        personalRecords: WorkoutCalculator.calculatePersonalRecords(nextSessions),
      );
    } catch (_) {}
  }

  List<ExercisePerformanceHistoryEntry> historyForExercise(String exerciseId) {
    return WorkoutCalculator.calculateExerciseHistory(
      exerciseId,
      state.completedSessions,
    );
  }

  /// Refreshes workout data from the remote repository (catalog, history, active session).
  Future<void> refreshWorkoutData() async {
    try {
      final exercisesFuture = _workoutRepository.getAllExercises();
      final sessionsFuture = _workoutRepository.getCompletedSessions();
      final activeFuture = _workoutRepository.getActiveSession();

      final results = await Future.wait([
        exercisesFuture,
        sessionsFuture,
        activeFuture,
      ]);

      if (!mounted) return;

      final exercises = results[0] as List<Exercise>;
      final sessions = results[1] as List<WorkoutSession>;
      final active = results[2] as WorkoutSession?;

      final weeklySummary = WorkoutCalculator.calculateWorkoutSummary(sessions);
      final prs = WorkoutCalculator.calculatePersonalRecords(sessions);

      state = state.copyWith(
        filteredExercises: exercises,
        allExercises: exercises,
        completedSessions: sessions,
        weeklySummary: weeklySummary,
        personalRecords: prs,
        activeSession: active,
      );
      if (active != null) {
        _syncLockScreenPanel();
      }
    } catch (_) {
      // Retain existing state on failure without falling back to mock data
    }
  }
}

/// Repository provider preserving workout sessions across screen navigation.
///
/// Follows the strict repository selection matrix:
/// - Debug + Dev Mode Enabled -> Local mock repository
/// - Authenticated -> Remote API repository
/// - Unauthenticated with Dev Mode disabled -> Blocked; never falls back to mock
final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  ref.watch(authControllerProvider.select((state) => state.currentUser?.id));
  switch (target) {
    case RepositoryTargetType.localMock:
      return LocalDevelopmentWorkoutRepository(seedInitialHistory: true);
    case RepositoryTargetType.remoteApi:
      return RemoteWorkoutRepository(ref.watch(caloriApiClientProvider));
    case RepositoryTargetType.unauthenticatedBlock:
      throw const CaloriUnauthenticatedRepositoryAccessException(
        'Cannot access WorkoutRepository while unauthenticated when Development Mode is disabled.',
      );
  }
});

/// Main Workout Dashboard & Logger state notifier provider.
final workoutControllerProvider =
    StateNotifierProvider<WorkoutController, WorkoutDashboardState>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  final companionController = ref.watch(kiboCompanionProvider.notifier);
  if (target == RepositoryTargetType.unauthenticatedBlock) {
    return WorkoutController(
      repository: LocalDevelopmentWorkoutRepository(seedInitialHistory: false),
      companionController: companionController,
    );
  }
  final repository = ref.watch(workoutRepositoryProvider);
  final notificationService = ref.watch(localNotificationServiceProvider);
  final liveActivityService = ref.watch(workoutLiveActivityServiceProvider);
  final controller = WorkoutController(
    repository: repository,
    companionController: companionController,
    notificationService: notificationService,
    liveActivityService: liveActivityService,
  );
  if (target == RepositoryTargetType.remoteApi) {
    Future.microtask(() => controller.refreshWorkoutData());
  }
  return controller;
});
