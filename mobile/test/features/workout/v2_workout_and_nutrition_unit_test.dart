import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/exercise_guide_catalog.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_program_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('V2 Exercise Catalog & Cardio Section', () {
    test('contains 90+ unique exercises including dedicated cardio entries', () {
      final catalog = ExerciseGuideCatalog.richExerciseCatalog;
      expect(catalog.length, greaterThanOrEqualTo(90));

      final ids = catalog.map((e) => e.id).toSet();
      expect(ids.length, equals(catalog.length));

      final cardio = catalog.where((e) => e.isCardio).toList();
      expect(cardio.length, greaterThanOrEqualTo(11));
      expect(
        cardio.any((e) => e.id == 'ex_cardio_incline_walk'),
        isTrue,
      );
      expect(
        cardio.any((e) => e.id == 'ex_cardio_stairmaster'),
        isTrue,
      );
    });

    test('resolves biomechanical tracking modes accurately', () {
      final bench = ExerciseGuideCatalog.findById('ex_barbell_bench_press')!;
      final dbPress = ExerciseGuideCatalog.findById('ex_incline_db_press')!;
      final lat = ExerciseGuideCatalog.findById('ex_lat_pulldown')!;
      final sidePlank = ExerciseGuideCatalog.findById('ex_side_plank')!;
      final inclineWalk = ExerciseGuideCatalog.findById('ex_cardio_incline_walk')!;

      expect(bench.resolvedTrackingMode, ExerciseTrackingMode.barbellTotal);
      expect(dbPress.resolvedTrackingMode, ExerciseTrackingMode.dumbbellPerHand);
      expect(lat.resolvedTrackingMode, ExerciseTrackingMode.machineOrCable);
      expect(sidePlank.resolvedTrackingMode, ExerciseTrackingMode.timedIsometric);
      expect(inclineWalk.resolvedTrackingMode, ExerciseTrackingMode.cardio);
    });
  });

  group('4-Tier Program Exercise Resolver & Snapshot Persistence', () {
    test('never drops or garbles UUID slots when catalog filter is active', () {
      const uuidSlot = WorkoutProgramExercise(
        exerciseId: '550e8400-e29b-41d4-a716-446655440000',
        targetSets: 3,
        targetRepsMin: 10,
        targetRepsMax: 12,
        restSeconds: 120,
        targetWeightKg: 14.0,
        exerciseNameTr: 'Özel Dambıl Çekiş',
        exerciseNameEn: 'Custom Dumbbell Pull',
        equipment: ExerciseEquipment.dumbbell,
        muscleGroups: [MuscleGroup.back],
        trackingMode: ExerciseTrackingMode.dumbbellPerHand,
        weightEntryMode: WeightEntryMode.perHand,
      );

      final roundTripped = WorkoutProgramExercise.fromJson(uuidSlot.toJson());
      expect(roundTripped.exerciseNameTr, 'Özel Dambıl Çekiş');
      expect(roundTripped.weightEntryMode, WeightEntryMode.perHand);

      final resolved = WorkoutExerciseResolver.resolveSlot(roundTripped);
      expect(resolved.nameTr, 'Özel Dambıl Çekiş');
      expect(resolved.nameTr.contains('550e8400'), isFalse);

      final controller = WorkoutController(
        repository: LocalDevelopmentWorkoutRepository(seedInitialHistory: false),
        companionController: KiboCompanionController(),
      );
      final program = WorkoutProgram(
        id: 'custom_test',
        nameTr: 'Test Program',
        nameEn: 'Test Program',
        descriptionTr: '',
        descriptionEn: '',
        daysPerWeek: 1,
        levelTr: 'Özel',
        levelEn: 'Custom',
        isCustom: true,
        days: [
          WorkoutProgramDay(
            id: 'd1',
            nameTr: 'Gün 1',
            nameEn: 'Day 1',
            focusTr: 'Test',
            focusEn: 'Test',
            estimatedMinutes: 45,
            exercises: [roundTripped],
          ),
        ],
      );

      final session = controller.startWorkoutFromProgramDay(
        program: program,
        day: program.days.first,
      );
      expect(session.exercises.length, 1);
      expect(session.exercises.first.exercise.nameTr, 'Özel Dambıl Çekiş');
      expect(session.exercises.first.effectiveRestSeconds, 120);
      expect(
        session.exercises.first.effectiveWeightEntryMode,
        WeightEntryMode.perHand,
      );
    });

    test('doubles per-hand dumbbell volume and tags cardio deduplication id', () async {
      const perHandSet = WorkoutSet(
        id: 's1',
        setNumber: 1,
        weightKg: 15.0,
        reps: 10,
        isCompleted: true,
        weightEntryMode: WeightEntryMode.perHand,
        setType: WorkoutSetType.dropSet,
      );
      expect(perHandSet.effectiveTotalWeightKg, 30.0);
      expect(perHandSet.volumeKg, 300.0);

      final controller = WorkoutController(
        repository: LocalDevelopmentWorkoutRepository(seedInitialHistory: false),
        companionController: KiboCompanionController(),
      );
      controller.startOrResumeWorkoutSession();
      final cardioEx = ExerciseGuideCatalog.findById('ex_cardio_incline_walk')!;
      controller.addExerciseToActiveSession(cardioEx);
      final activeCardio = controller.state.activeSession!.exercises.last;
      controller.toggleSetCompletion(
        workoutExerciseId: activeCardio.id,
        setId: activeCardio.sets.first.id,
      );
      final ok = await controller.finishActiveWorkout(durationMinutesOverride: 30);
      expect(ok, isTrue);
      expect(
        controller.state.completedSessions.first.healthDeduplicationId,
        isNotNull,
      );
    });
  });

  group('Smart Nutrition Portion Unit Engine (FoodPortionUnit)', () {
    Food makeFood(String nameTr, String nameEn, {double grams = 100}) {
      return Food(
        id: 'test_${nameEn.toLowerCase()}',
        nameTr: nameTr,
        nameEn: nameEn,
        nutritionPer100g: const MacronutrientValues(
          caloriesKcal: 100,
          proteinGrams: 5,
          carbsGrams: 15,
          fatGrams: 2,
        ),
        defaultServing: FoodServing(
          labelTr: '1 porsiyon ($grams g)',
          labelEn: '1 serving ($grams g)',
          grams: grams,
        ),
      );
    }

    test('detects natural units for common Turkish & English foods', () {
      expect(makeFood('Elma', 'Apple', grams: 180).resolvedPortionUnit, FoodPortionUnit.piece);
      expect(makeFood('Haşlanmış Yumurta', 'Boiled Egg', grams: 50).resolvedPortionUnit, FoodPortionUnit.piece);
      expect(makeFood('Tam Buğday Ekmek', 'Whole Wheat Bread', grams: 30).resolvedPortionUnit, FoodPortionUnit.slice);
      expect(makeFood('Mercimek Çorbası', 'Lentil Soup', grams: 250).resolvedPortionUnit, FoodPortionUnit.bowl);
      expect(makeFood('Ayran', 'Ayran', grams: 200).resolvedPortionUnit, FoodPortionUnit.cup);
      expect(makeFood('Zeytinyağı', 'Olive Oil', grams: 14).resolvedPortionUnit, FoodPortionUnit.tablespoon);
      expect(makeFood('Whey Protein Tozu', 'Whey Protein Powder', grams: 30).resolvedPortionUnit, FoodPortionUnit.scoop);
      expect(makeFood('Tavuk Göğsü (Çiğ)', 'Chicken Breast (Raw)', grams: 100).resolvedPortionUnit, FoodPortionUnit.gram);
    });
  });
}
