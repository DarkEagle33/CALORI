import 'workout_models.dart';

/// Repository abstraction for exercise catalog querying, active workout session
/// management, and date-organized workout history persistence.
abstract class WorkoutRepository {
  /// Returns all exercises in the catalog.
  Future<List<Exercise>> getAllExercises();

  /// Searches and filters exercises by query string, optional muscle group, and optional equipment.
  Future<List<Exercise>> searchAndFilterExercises({
    String query = '',
    MuscleGroup? muscleGroup,
    ExerciseEquipment? equipment,
  });

  /// Returns all completed workout sessions sorted newest-first.
  Future<List<WorkoutSession>> getCompletedSessions();

  /// Returns the currently active (in-progress) workout session, or null if none is active.
  Future<WorkoutSession?> getActiveSession();

  /// Saves or updates the currently active workout session.
  Future<void> saveActiveSession(WorkoutSession? session);

  /// Saves a completed workout session to history and clears the active session.
  Future<List<WorkoutSession>> completeAndRecordSession(WorkoutSession completedSession);

  /// Clears all completed workout history (used to preview or test empty states).
  Future<List<WorkoutSession>> clearHistory();

  /// Restores the initial development sample workout history.
  Future<List<WorkoutSession>> restoreSampleHistory();
}

/// Clearly identified local development implementation of [WorkoutRepository].
///
/// Documented as development in-memory storage (consistent with [LocalDevelopmentNutritionRepository]),
/// not production cloud synchronization.
class LocalDevelopmentWorkoutRepository implements WorkoutRepository {
  LocalDevelopmentWorkoutRepository({
    bool seedInitialHistory = true,
  }) {
    if (seedInitialHistory) {
      _seedSampleHistory();
    }
  }

  /// Representative local development exercise catalog covering all 9 required muscle groups:
  /// Chest, Back, Shoulders, Biceps, Triceps, Legs, Glutes, Core, and Full Body.
  static const List<Exercise> devExerciseCatalog = [
    Exercise(
      id: 'ex_incline_db_press',
      nameEn: 'Incline Dumbbell Bench Press (Dev Catalog)',
      nameTr: 'Eğimli Dambıl Bench Press (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Set bench to 30 degrees. Lower dumbbells with controlled scapular retraction and press upward.',
      instructionsTr:
          'Sehpayı 30 dereceye ayarlayın. Kürek kemiklerini sabitleyerek dambılları kontrollü indirin ve yukarı itin.',
      imageAssetRef: 'assets/exercises/mock_incline_db_press.png',
    ),
    Exercise(
      id: 'ex_seated_cable_row',
      nameEn: 'Seated Cable Row (Dev Catalog)',
      nameTr: 'Oturarak Kablo Çekiş (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Keep torso upright, pull handle toward lower ribs while squeezing lats and rhomboids.',
      instructionsTr:
          'Gövdeyi dik tutun, sırt kaslarını sıkarak tutamağı alt kaburgalara doğru çekin.',
      imageAssetRef: 'assets/exercises/mock_seated_cable_row.png',
    ),
    Exercise(
      id: 'ex_overhead_barbell_press',
      nameEn: 'Overhead Barbell Press (Dev Catalog)',
      nameTr: 'Ayakta Halter Omuz Pres (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Brace core and glutes, press barbell vertically overhead to full lockout without hyperextending lower back.',
      instructionsTr:
          'Merkez bölgeyi sıkın, beli bükmeden halteri baş üstüne dikey olarak itin.',
    ),
    Exercise(
      id: 'ex_dumbbell_bicep_curl',
      nameEn: 'Alternating Dumbbell Bicep Curl (Dev Catalog)',
      nameTr: 'Dambıl Biceps Curl (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep elbows pinned by your sides, supinate wrists as you curl upward, and lower under control.',
      instructionsTr:
          'Dirsekleri gövde yanında sabit tutun, bilekleri dışa çevirerek kaldırın ve kontrollü indirin.',
    ),
    Exercise(
      id: 'ex_cable_tricep_pushdown',
      nameEn: 'Cable Rope Tricep Pushdown (Dev Catalog)',
      nameTr: 'Kablo İp Triceps İtiş (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Extend forearms downward until elbows lock out, keeping upper arms stationary.',
      instructionsTr:
          'Üst kolları sabit tutarak dirsekler tam açılana kadar ön kolları aşağı doğru itin.',
    ),
    Exercise(
      id: 'ex_barbell_back_squat',
      nameEn: 'Barbell Back Squat (Dev Catalog)',
      nameTr: 'Halter Arka Squat (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Rest bar on upper traps, descend until hips crease below parallel while tracking knees over toes, then drive up.',
      instructionsTr:
          'Barı üst trapezlere yerleştirin, dizleri ayak ucuyla hizalayarak paralel altına inin ve yukarı sürün.',
      imageAssetRef: 'assets/exercises/mock_barbell_squat.png',
    ),
    Exercise(
      id: 'ex_machine_hip_thrust',
      nameEn: 'Glute Bridge / Hip Thrust Machine (Dev Catalog)',
      nameTr: 'Makine Hip Thrust / Kalça İtiş (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.glutes, MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Drive through heels to extend hips fully, pause briefly with neutral spine at top.',
      instructionsTr:
          'Topuklardan güç alarak kalçayı tam açın, üst noktada omurgayı nötr tutarak kısa süre bekleyin.',
    ),
    Exercise(
      id: 'ex_bodyweight_plank_knee_raise',
      nameEn: 'Core Plank & Controlled Knee Tuck (Dev Catalog)',
      nameTr: 'Core Plank ve Diz Çekiş (Geliştirici Kataloğu)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      instructionsEn:
          'Maintain a rigid hollow-body plank position and draw knees alternately toward chest.',
      instructionsTr:
          'Sabit bir plank pozisyonunu koruyun ve dizleri sırayla göğse doğru kontrollü çekin.',
    ),
    Exercise(
      id: 'ex_kettlebell_clean_press',
      nameEn: 'Full-Body Kettlebell Clean & Press (Dev Catalog)',
      nameTr: 'Tüm Vücut Kettlebell Clean & Press (Geliştirici Kataloğu)',
      muscleGroups: [
        MuscleGroup.fullBody,
        MuscleGroup.shoulders,
        MuscleGroup.legs,
        MuscleGroup.core,
      ],
      equipment: ExerciseEquipment.kettlebell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips to clean kettlebell to rack position, then drive overhead into a stable lockout.',
      instructionsTr:
          'Kalça menteşesi ile kettlebelli omuz hizasına alın, ardından baş üstüne dengeli şekilde itin.',
    ),
  ];

  final List<WorkoutSession> _completedSessions = [];
  WorkoutSession? _activeSession;

  void _seedSampleHistory() {
    _completedSessions.clear();
    final inclinePress = devExerciseCatalog[0];
    final cableRow = devExerciseCatalog[1];
    final squat = devExerciseCatalog[5];
    final hipThrust = devExerciseCatalog[6];

    // Earlier session (2026-04-04) — allows cross-session comparison
    _completedSessions.add(
      WorkoutSession(
        id: 'seed_workout_2026_04_04',
        dateKey: '2026-04-04',
        titleEn: 'Upper Body Foundation (Dev Mock)',
        titleTr: 'Üst Vücut Temel Antrenman (Geliştirici Mock)',
        startTime: DateTime.utc(2026, 4, 4, 17, 0),
        endTime: DateTime.utc(2026, 4, 4, 17, 45),
        durationMinutes: 45,
        isCompleted: true,
        notes: 'Smooth tempo, focused on scapular control.',
        exercises: [
          WorkoutExercise(
            id: 'seed_we_1',
            exercise: inclinePress,
            sets: const [
              WorkoutSet(
                id: 'seed_set_1',
                setNumber: 1,
                weightKg: 24.0,
                reps: 10,
                rpe: 7.5,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'seed_set_2',
                setNumber: 2,
                weightKg: 26.0,
                reps: 10,
                rpe: 8.0,
                isCompleted: true,
              ),
            ],
          ),
          WorkoutExercise(
            id: 'seed_we_2',
            exercise: cableRow,
            sets: const [
              WorkoutSet(
                id: 'seed_set_3',
                setNumber: 1,
                weightKg: 55.0,
                reps: 12,
                rpe: 8.0,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'seed_set_4',
                setNumber: 2,
                weightKg: 60.0,
                reps: 10,
                rpe: 8.5,
                isCompleted: true,
              ),
            ],
          ),
        ],
      ),
    );

    // Reference today session (2026-04-06)
    _completedSessions.add(
      WorkoutSession(
        id: 'seed_workout_2026_04_06',
        dateKey: '2026-04-06',
        titleEn: 'Upper & Lower Strength Progression (Dev Mock)',
        titleTr: 'Üst ve Alt Vücut Kuvvet Gelişimi (Geliştirici Mock)',
        startTime: DateTime.utc(2026, 4, 6, 18, 0),
        endTime: DateTime.utc(2026, 4, 6, 18, 50),
        durationMinutes: 50,
        isCompleted: true,
        notes: 'Strong progression on Incline Press and Squat.',
        exercises: [
          WorkoutExercise(
            id: 'seed_we_3',
            exercise: inclinePress,
            sets: const [
              WorkoutSet(
                id: 'seed_set_5',
                setNumber: 1,
                weightKg: 28.0,
                reps: 10,
                rpe: 8.0,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'seed_set_6',
                setNumber: 2,
                weightKg: 28.0,
                reps: 10,
                rpe: 8.5,
                isCompleted: true,
              ),
            ],
          ),
          WorkoutExercise(
            id: 'seed_we_4',
            exercise: squat,
            sets: const [
              WorkoutSet(
                id: 'seed_set_7',
                setNumber: 1,
                weightKg: 90.0,
                reps: 8,
                rpe: 8.0,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'seed_set_8',
                setNumber: 2,
                weightKg: 95.0,
                reps: 8,
                rpe: 8.5,
                isCompleted: true,
              ),
            ],
          ),
          WorkoutExercise(
            id: 'seed_we_5',
            exercise: hipThrust,
            sets: const [
              WorkoutSet(
                id: 'seed_set_9',
                setNumber: 1,
                weightKg: 110.0,
                reps: 10,
                rpe: 8.0,
                isCompleted: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Exercise> getAllExercisesSync() => List.unmodifiable(devExerciseCatalog);

  List<Exercise> searchAndFilterExercisesSync({
    String query = '',
    MuscleGroup? muscleGroup,
    ExerciseEquipment? equipment,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    return devExerciseCatalog.where((exercise) {
      final matchesQuery = normalizedQuery.isEmpty ||
          exercise.nameEn.toLowerCase().contains(normalizedQuery) ||
          exercise.nameTr.toLowerCase().contains(normalizedQuery);
      final matchesMuscle = muscleGroup == null ||
          exercise.muscleGroups.contains(muscleGroup);
      final matchesEquipment =
          equipment == null || exercise.equipment == equipment;
      return matchesQuery && matchesMuscle && matchesEquipment;
    }).toList(growable: false);
  }

  List<WorkoutSession> getCompletedSessionsSync() {
    final sorted = List<WorkoutSession>.from(_completedSessions)
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    return List.unmodifiable(sorted);
  }

  WorkoutSession? getActiveSessionSync() => _activeSession;

  void saveActiveSessionSync(WorkoutSession? session) {
    _activeSession = session;
  }

  List<WorkoutSession> completeAndRecordSessionSync(
    WorkoutSession completedSession,
  ) {
    _activeSession = null;
    _completedSessions.add(completedSession.copyWith(isCompleted: true));
    return getCompletedSessionsSync();
  }

  List<WorkoutSession> clearHistorySync() {
    _completedSessions.clear();
    return getCompletedSessionsSync();
  }

  List<WorkoutSession> restoreSampleHistorySync() {
    _seedSampleHistory();
    return getCompletedSessionsSync();
  }

  // ===========================================================================
  // Asynchronous WorkoutRepository Overrides (Option B)
  // ===========================================================================

  @override
  Future<List<Exercise>> getAllExercises() async => getAllExercisesSync();

  @override
  Future<List<Exercise>> searchAndFilterExercises({
    String query = '',
    MuscleGroup? muscleGroup,
    ExerciseEquipment? equipment,
  }) async =>
      searchAndFilterExercisesSync(
        query: query,
        muscleGroup: muscleGroup,
        equipment: equipment,
      );

  @override
  Future<List<WorkoutSession>> getCompletedSessions() async =>
      getCompletedSessionsSync();

  @override
  Future<WorkoutSession?> getActiveSession() async => getActiveSessionSync();

  @override
  Future<void> saveActiveSession(WorkoutSession? session) async =>
      saveActiveSessionSync(session);

  @override
  Future<List<WorkoutSession>> completeAndRecordSession(
    WorkoutSession completedSession,
  ) async =>
      completeAndRecordSessionSync(completedSession);

  @override
  Future<List<WorkoutSession>> clearHistory() async => clearHistorySync();

  @override
  Future<List<WorkoutSession>> restoreSampleHistory() async =>
      restoreSampleHistorySync();
}
