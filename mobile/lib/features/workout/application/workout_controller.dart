import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../../companion/application/companion_controller.dart';
import '../../companion/domain/companion_models.dart';
import '../domain/exercise_guide_catalog.dart';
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
    this.activeSession,
  });

  final String referenceDateKey;
  final List<WorkoutSession> completedSessions;
  final WorkoutSummary weeklySummary;
  final Map<String, PersonalRecord> personalRecords;
  final String catalogSearchQuery;
  final MuscleGroup? selectedMuscleFilter;
  final ExerciseEquipment? selectedEquipmentFilter;
  final List<Exercise> filteredExercises;
  final WorkoutSession? activeSession;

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
    WorkoutSession? activeSession,
    bool clearActiveSession = false,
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
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
    );
  }
}

/// Controller coordinating exercise catalog filtering, workout session logging,
/// deterministic statistics, personal records, and Kibo contextual reactions.
class WorkoutController extends StateNotifier<WorkoutDashboardState> {
  WorkoutController({
    required WorkoutRepository repository,
    required KiboCompanionController companionController,
    String referenceDateKey = defaultReferenceDateKey,
  }) : _workoutRepository = repository,
       _kiboCompanion = companionController,
       super(_buildInitialState(repository, referenceDateKey));

  final WorkoutRepository _workoutRepository;
  final KiboCompanionController _kiboCompanion;
  int _idCounter = 200;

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
      activeSession: active,
    );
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
    state = state.copyWith(activeSession: newSession);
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
      final ex = ExerciseGuideCatalog.findById(slot.exerciseId) ??
          state.filteredExercises.cast<Exercise?>().firstWhere(
                (e) => e?.id == slot.exerciseId,
                orElse: () => null,
              );
      if (ex == null) continue;

      final advice = ProgressiveOverloadAdvisor.evaluate(
        exercise: ex,
        completedSessions: state.completedSessions,
        targetRepsMax: slot.targetRepsMax,
      );
      final defaultWeight = advice.suggestedWeightKg ??
          (ex.equipment == ExerciseEquipment.bodyweight ? 0.0 : 20.0);
      final defaultReps = advice.suggestedReps ?? slot.targetRepsMin;

      final sets = <WorkoutSet>[
        for (var i = 0; i < slot.targetSets; i++)
          WorkoutSet(
            id: _nextId('set'),
            setNumber: i + 1,
            weightKg: defaultWeight,
            reps: defaultReps,
            rpe: 8.0,
            isCompleted: false,
          ),
      ];

      plannedExercises.add(
        WorkoutExercise(
          id: _nextId('we'),
          exercise: ex,
          sets: sets,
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
    state = state.copyWith(activeSession: newSession);
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutStarted,
    );
    return newSession;
  }

  void addExerciseToActiveSession(Exercise exercise) {
    final session = state.activeSession;
    if (session == null) return;

    final newWorkoutExercise = WorkoutExercise(
      id: _nextId('we'),
      exercise: exercise,
      sets: [
        WorkoutSet(
          id: _nextId('set'),
          setNumber: 1,
          weightKg: exercise.equipment == ExerciseEquipment.bodyweight
              ? 0.0
              : 20.0,
          reps: 10,
          rpe: 7.5,
          isCompleted: false,
        ),
      ],
    );

    final updatedSession = session.copyWith(
      exercises: [...session.exercises, newWorkoutExercise],
    );
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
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
  }) {
    final session = state.activeSession;
    if (session == null) return false;
    if (!WorkoutCalculator.isValidWeightKg(weightKg) ||
        !WorkoutCalculator.isValidReps(reps) ||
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
  }) {
    final session = state.activeSession;
    if (session == null) return false;
    if (!WorkoutCalculator.isValidWeightKg(weightKg) ||
        !WorkoutCalculator.isValidReps(reps) ||
        !WorkoutCalculator.isValidRpe(rpe)) {
      return false;
    }

    final updatedExercises = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      final updatedSets = workoutExercise.sets.map((s) {
        if (s.id != setId) return s;
        return WorkoutSet(
          id: s.id,
          setNumber: s.setNumber,
          weightKg: weightKg,
          reps: reps,
          rpe: rpe,
          isCompleted: s.isCompleted,
          notes: notes,
        );
      }).toList(growable: false);
      return workoutExercise.copyWith(sets: updatedSets);
    }).toList(growable: false);

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);
    return true;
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

    final updatedExercises = session.exercises.map((workoutExercise) {
      if (workoutExercise.id != workoutExerciseId) {
        return workoutExercise;
      }
      parentExercise = workoutExercise.exercise;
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

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _saveActiveSession(updatedSession);
    state = state.copyWith(activeSession: updatedSession);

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

  void triggerRestBetweenSets() {
    _kiboCompanion.triggerContextualReaction(
      KiboContextualReaction.workoutRestingBetweenSets,
    );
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

      state = state.copyWith(
        completedSessions: nextSessions,
        weeklySummary: nextSummary,
        personalRecords: nextPrs,
        clearActiveSession: true,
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

  /// Discards the active workout session without saving it to history.
  void discardActiveWorkout() {
    _saveActiveSession(null);
    state = state.copyWith(clearActiveSession: true);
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
        completedSessions: sessions,
        weeklySummary: weeklySummary,
        personalRecords: prs,
        activeSession: active,
      );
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
  final controller = WorkoutController(
    repository: repository,
    companionController: companionController,
  );
  if (target == RepositoryTargetType.remoteApi) {
    Future.microtask(() => controller.refreshWorkoutData());
  }
  return controller;
});
