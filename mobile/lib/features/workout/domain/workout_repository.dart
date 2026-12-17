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
    // Expanded & Diversified Catalog
    Exercise(
      id: 'ex_barbell_bench_press',
      nameEn: 'Barbell Bench Press',
      nameTr: 'Barbell Bench Press (Göğüs Pres)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Lie flat on bench, lower bar to mid-chest with control, press to lockout.',
      instructionsTr:
          'Benchte sırtüstü uzanın, barı göğüs ortasına kontrollü indirin ve yukarı itin.',
    ),
    Exercise(
      id: 'ex_cable_chest_fly',
      nameEn: 'Cable Chest Fly',
      nameTr: 'Kablo Göğüs Açış (Cable Fly)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep a slight elbow bend and sweep cable handles together in front of mid-chest.',
      instructionsTr:
          'Dirsekleri hafif bükülü tutup kabloları göğüs ortasında birbirine yaklaştırın.',
    ),
    Exercise(
      id: 'ex_chest_dips',
      nameEn: 'Parallel Bar Dips',
      nameTr: 'Paralel Bar Dips',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Lean slightly forward, lower until shoulders are below elbows, press back up.',
      instructionsTr:
          'Gövdeyi hafif öne eğerek kontrollü inin ve göğüs/triceps gücüyle yukarı itin.',
    ),
    Exercise(
      id: 'ex_push_up',
      nameEn: 'Push-Up',
      nameTr: 'Şınav (Push-Up)',
      muscleGroups: [MuscleGroup.chest, MuscleGroup.triceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      instructionsEn:
          'Maintain a rigid plank line, lower chest toward floor, press back up.',
      instructionsTr:
          'Gövdeyi düz plank hizasında tutup göğsü yere yaklaştırın ve geri itin.',
    ),
    Exercise(
      id: 'ex_lat_pulldown',
      nameEn: 'Lat Pulldown',
      nameTr: 'Lat Pulldown (Sırt Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Pull bar down to upper chest by driving elbows toward ribs.',
      instructionsTr:
          'Dirsekleri kaburgalara doğru çekerek barı üst göğse indirin.',
    ),
    Exercise(
      id: 'ex_pull_up',
      nameEn: 'Pull-Up',
      nameTr: 'Barfiks (Pull-Up)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.bodyweight,
      instructionsEn:
          'Grip bar slightly wider than shoulders, pull chest toward bar, lower slowly.',
      instructionsTr:
          'Barı omuz genişliğinden biraz açık tutun, göğsü bara çekip yavaşça inin.',
    ),
    Exercise(
      id: 'ex_barbell_row',
      nameEn: 'Barbell Bent-Over Row',
      nameTr: 'Barbell Row (Eğilerek Sırt Çekiş)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge torso forward with neutral spine and row bar toward lower ribcage.',
      instructionsTr:
          'Omurgayı düz tutup öne eğilin ve barı alt göğüs hizasına çekin.',
    ),
    Exercise(
      id: 'ex_one_arm_db_row',
      nameEn: 'One-Arm Dumbbell Row',
      nameTr: 'Tek Kol Dambıl Row',
      muscleGroups: [MuscleGroup.back, MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Brace one hand on bench, row dumbbell toward hip keeping back flat.',
      instructionsTr:
          'Bir elinizi sehpaya sabitleyip sırtı düz tutarak dambılı kalça hizasına çekin.',
    ),
    Exercise(
      id: 'ex_face_pull',
      nameEn: 'Cable Face Pull',
      nameTr: 'Kablo Face Pull (Arka Omuz & Sırt)',
      muscleGroups: [MuscleGroup.back, MuscleGroup.shoulders],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Pull rope toward forehead while externally rotating hands and squeezing rear delts.',
      instructionsTr:
          'Halatı alnınıza doğru çekerken elleri dışa açıp arka omuz ve üst sırtı sıkın.',
    ),
    Exercise(
      id: 'ex_deadlift',
      nameEn: 'Conventional Barbell Deadlift',
      nameTr: 'Klasik Halter Deadlift',
      muscleGroups: [MuscleGroup.back, MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge hips with neutral spine, push floor away with legs, lock out hips at top.',
      instructionsTr:
          'Omurgayı düz tutup bacaklarla yeri iterek halteri kalça kilidine kadar kaldırın.',
    ),
    Exercise(
      id: 'ex_db_lateral_raise',
      nameEn: 'Dumbbell Lateral Raise',
      nameTr: 'Dambıl Yan Omuz Açış (Lateral Raise)',
      muscleGroups: [MuscleGroup.shoulders],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Raise dumbbells to shoulder height with slight elbow bend, lower smoothly.',
      instructionsTr:
          'Dirsekleri hafif bükülü tutup dambılları omuz hizasına kaldırın ve kontrollü indirin.',
    ),
    Exercise(
      id: 'ex_cable_front_raise',
      nameEn: 'Cable Front Raise',
      nameTr: 'Cable Front Raise (Kablo Ön Omuz)',
      muscleGroups: [MuscleGroup.shoulders],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Hold low-pulley handle with straight arm and raise smoothly to shoulder level.',
      instructionsTr:
          'Alt kabloyu düz kolla tutup omuz hizasına kontrollü kaldırın ve yavaşça indirin.',
    ),
    Exercise(
      id: 'ex_db_shoulder_press',
      nameEn: 'Seated Dumbbell Shoulder Press',
      nameTr: 'Oturarak Dambıl Omuz Pres',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Press dumbbells smoothly overhead from ear level without arching lower back.',
      instructionsTr:
          'Beli bükmeden dambılları kulak hizasından baş üstüne kontrollü itin.',
    ),
    Exercise(
      id: 'ex_rear_delt_fly',
      nameEn: 'Reverse Dumbbell Fly',
      nameTr: 'Arka Omuz Açış (Rear Delt Fly)',
      muscleGroups: [MuscleGroup.shoulders, MuscleGroup.back],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Hinge torso forward and sweep arms wide to target posterior deltoids.',
      instructionsTr:
          'Öne eğilip kolları yanlara açarak arka omuz kaslarını hedefleyin.',
    ),
    Exercise(
      id: 'ex_ez_bar_curl',
      nameEn: 'EZ-Bar Bicep Curl',
      nameTr: 'Z-Bar Biceps Curl',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep elbows tucked at sides and curl EZ-bar smoothly to shoulder height.',
      instructionsTr:
          'Dirsekleri gövde yanında sabit tutup Z-barı omuz hizasına kontrollü kaldırın.',
    ),
    Exercise(
      id: 'ex_hammer_curl',
      nameEn: 'Dumbbell Hammer Curl',
      nameTr: 'Dambıl Hammer Curl (Çekiç)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Curl dumbbells with neutral palms facing inward to train biceps and brachialis.',
      instructionsTr:
          'Avuç içleri birbirine bakacak şekilde nötr tutuşla dambılları kaldırın.',
    ),
    Exercise(
      id: 'ex_preacher_curl',
      nameEn: 'Preacher Curl',
      nameTr: 'Preacher Curl (Sehpada Biceps)',
      muscleGroups: [MuscleGroup.biceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Rest upper arms flat on preacher pad, curl weight up and lower slowly.',
      instructionsTr:
          'Üst kolları sehpaya tam yaslayıp kontrollü kaldırın ve yavaşça indirin.',
    ),
    Exercise(
      id: 'ex_skull_crusher',
      nameEn: 'EZ-Bar Skull Crusher',
      nameTr: 'Alna Triceps (Skull Crusher)',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep elbows narrow and stationary, lower EZ-bar behind forehead and extend up.',
      instructionsTr:
          'Dirsekleri dar ve sabit tutup Z-barı alnın hemen arkasına indirin ve yukarı kilitleyin.',
    ),
    Exercise(
      id: 'ex_overhead_tricep_ext',
      nameEn: 'Overhead Dumbbell Tricep Extension',
      nameTr: 'Baş Üstü Dambıl Triceps Uzatma',
      muscleGroups: [MuscleGroup.triceps],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Lower dumbbell behind head with elbows pointing up, extend fully to top.',
      instructionsTr:
          'Dirsekler yukarı bakacak şekilde dambılı baş arkasına indirip tam yukarı açın.',
    ),
    Exercise(
      id: 'ex_romanian_deadlift',
      nameEn: 'Romanian Deadlift',
      nameTr: 'Romanian Deadlift (Arka Bacak)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.back],
      equipment: ExerciseEquipment.barbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips with soft knees, keep bar close to legs, drive hips forward.',
      instructionsTr:
          'Dizleri hafif kırıp kalçadan menteşe hareketi yapın, barı bacaklara yakın indirin.',
    ),
    Exercise(
      id: 'ex_leg_press',
      nameEn: 'Leg Press',
      nameTr: 'Leg Press (Bacak İtiş)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Lower sled under control without lifting lower back off pad, press through midfoot.',
      instructionsTr:
          'Belinizi sehpadan kaldırmadan ağırlığı indirin ve ayak ortasından itin.',
    ),
    Exercise(
      id: 'ex_bulgarian_split_squat',
      nameEn: 'Bulgarian Split Squat',
      nameTr: 'Bulgarian Split Squat',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Rear foot elevated on bench, lower front knee smoothly and drive through heel.',
      instructionsTr:
          'Arka ayağı sehpaya yerleştirip ön dizle kontrollü inin ve topuktan kalkın.',
    ),
    Exercise(
      id: 'ex_leg_extension',
      nameEn: 'Seated Leg Extension',
      nameTr: 'Leg Extension (Ön Bacak Makine)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Extend knees smoothly until quads are fully contracted, lower with control.',
      instructionsTr:
          'Ön bacak kaslarını üst noktada 1 saniye sıkarak dizleri açın ve kontrollü inin.',
    ),
    Exercise(
      id: 'ex_lying_leg_curl',
      nameEn: 'Lying Leg Curl',
      nameTr: 'Lying Leg Curl (Arka Bacak Makine)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Keep hips pressed into pad and curl roller toward glutes smoothly.',
      instructionsTr:
          'Kalçayı sehpadan kaldırmadan silindiri arka bacakla kendinize doğru çekin.',
    ),
    Exercise(
      id: 'ex_standing_calf_raise',
      nameEn: 'Standing Calf Raise',
      nameTr: 'Ayakta Baldır Kaldırma (Calf Raise)',
      muscleGroups: [MuscleGroup.legs],
      equipment: ExerciseEquipment.machine,
      category: ExerciseCategory.isolation,
      instructionsEn:
          'Lower heels for a full stretch, press high onto balls of feet and pause.',
      instructionsTr:
          'Topukları tam esnemeye indirip parmak ucunda yükselerek 1 saniye sıkın.',
    ),
    Exercise(
      id: 'ex_walking_lunge',
      nameEn: 'Dumbbell Walking Lunge',
      nameTr: 'Dambıl Walking Lunge (İleri Adım)',
      muscleGroups: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core],
      equipment: ExerciseEquipment.dumbbell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Step forward with upright torso, lower back knee near floor, drive forward.',
      instructionsTr:
          'Dik duruşla ileri adım atın, arka dizi yere yaklaştırıp öndeki bacakla yükselin.',
    ),
    Exercise(
      id: 'ex_hanging_leg_raise',
      nameEn: 'Hanging Leg Raise',
      nameTr: 'Barfiks Barında Bacak Kaldırma',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.bodyweight,
      category: ExerciseCategory.coreStability,
      instructionsEn:
          'Hang steadily without swinging and curl pelvis/legs upward with abs.',
      instructionsTr:
          'Sallanmadan asılıp karın kaslarıyla kalça ve bacakları yukarı doğru kıvırın.',
    ),
    Exercise(
      id: 'ex_cable_crunch',
      nameEn: 'Kneeling Cable Crunch',
      nameTr: 'Diz Üstü Kablo Mekik (Cable Crunch)',
      muscleGroups: [MuscleGroup.core],
      equipment: ExerciseEquipment.cable,
      category: ExerciseCategory.coreStability,
      instructionsEn:
          'Hold rope by temples, round upper spine downward while contracting abs.',
      instructionsTr:
          'Halatı baş yanında tutup karın kaslarını sıkarak üst gövdeyi aşağı bükün.',
    ),
    Exercise(
      id: 'ex_kettlebell_swing',
      nameEn: 'Kettlebell Swing',
      nameTr: 'Kettlebell Swing',
      muscleGroups: [MuscleGroup.fullBody, MuscleGroup.glutes, MuscleGroup.legs, MuscleGroup.back],
      equipment: ExerciseEquipment.kettlebell,
      category: ExerciseCategory.compound,
      instructionsEn:
          'Hinge at hips and snap glutes explosively to swing kettlebell to chest height.',
      instructionsTr:
          'Kalçadan menteşe yapıp kalçayı patlayıcı şekilde kilitleyerek kettlebelli göğüs hizasına savurun.',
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
