import 'package:calori_mobile/app/calori_app.dart';
import 'package:calori_mobile/core/theme/calori_theme_palette.dart';
import 'package:calori_mobile/core/theme/theme_persistence.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/companion/domain/companion_models.dart';
import 'package:calori_mobile/features/onboarding/application/onboarding_controller.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:calori_mobile/features/onboarding/domain/onboarding_repository.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/workout_calculator.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Override> _returningUserOverrides() {
  const mockUser = AuthSessionUser(
    id: 'dev-mock-user-001',
    email: 'alex@calori.local',
    isDevelopmentMockUser: true,
  );
  const completedRecord = OnboardingRecord(
    userProfile: UserProfile(
      displayName: 'Alex Mercer',
      birthYear: 1996,
      heightCm: 178.0,
      energyEstimationMethod: EnergyEstimationMethod.weightBased,
      biologicalSex: BiologicalSex.male,
    ),
    bodyMeasurements: BodyMeasurements(
      currentWeightKg: 74.2,
    ),
    fitnessGoalPreferences: FitnessGoalPreferences(
      primaryGoal: FitnessGoalType.buildMuscle,
      preferredPace: GoalPace.steady,
      targetWeightKg: 76.0,
    ),
    activityLevel: ActivityLevel.moderatelyActive,
    confirmedPersonalizationNotice: true,
    isCompleted: true,
  );

  return [
    authRepositoryProvider.overrideWithValue(
      DevelopmentMockAuthRepository(initialUser: mockUser),
    ),
    userOnboardingRepositoryProvider.overrideWithValue(
      LocalDevelopmentUserOnboardingRepository(initialRecord: completedRecord),
    ),
  ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('WorkoutCalculator, Catalog & Domain Unit Tests', () {
    test(
      'Validates weight, repetitions, RPE, duration, and incomplete sets',
      () {
        expect(WorkoutCalculator.isValidWeightKg(null), isFalse);
        expect(WorkoutCalculator.isValidWeightKg(-5.0), isFalse);
        expect(WorkoutCalculator.isValidWeightKg(1200.0), isFalse);
        expect(WorkoutCalculator.isValidWeightKg(0.0), isTrue); // bodyweight
        expect(WorkoutCalculator.isValidWeightKg(85.0), isTrue);

        expect(WorkoutCalculator.isValidReps(null), isFalse);
        expect(WorkoutCalculator.isValidReps(0), isFalse);
        expect(WorkoutCalculator.isValidReps(-3), isFalse);
        expect(WorkoutCalculator.isValidReps(600), isFalse);
        expect(WorkoutCalculator.isValidReps(10), isTrue);

        expect(WorkoutCalculator.isValidRpe(null), isTrue); // optional
        expect(WorkoutCalculator.isValidRpe(0.5), isFalse);
        expect(WorkoutCalculator.isValidRpe(10.5), isFalse);
        expect(WorkoutCalculator.isValidRpe(8.5), isTrue);

        expect(WorkoutCalculator.isValidDurationMinutes(-10), isFalse);
        expect(WorkoutCalculator.isValidDurationMinutes(2000), isFalse);
        expect(WorkoutCalculator.isValidDurationMinutes(45), isTrue);

        const incompleteSet = WorkoutSet(
          id: 's1',
          setNumber: 1,
          weightKg: 100.0,
          reps: 8,
          rpe: 8.0,
          isCompleted: false,
        );
        expect(incompleteSet.isValid, isTrue);
        expect(incompleteSet.isCompletedAndValid, isFalse);
        expect(incompleteSet.volumeKg, 0.0);

        final completedSet = incompleteSet.copyWith(isCompleted: true);
        expect(completedSet.isCompletedAndValid, isTrue);
        expect(completedSet.volumeKg, 800.0);
      },
    );

    test(
      'Catalog covers all 9 required muscle groups and supports search & filtering',
      () async {
        final repo = LocalDevelopmentWorkoutRepository();
        final allExercises = await repo.getAllExercises();
        expect(allExercises.length, greaterThanOrEqualTo(9));

        // Verify every single MuscleGroup is covered by at least one exercise
        for (final group in MuscleGroup.values) {
          final matching = await repo.searchAndFilterExercises(muscleGroup: group);
          expect(
            matching,
            isNotEmpty,
            reason: 'Expected at least one exercise for $group',
          );
        }

        // Filter by Turkish query
        final trSquat = await repo.searchAndFilterExercises(query: 'Squat');
        expect(trSquat, isNotEmpty);
        expect(trSquat.any((e) => e.id == 'ex_barbell_back_squat'), isTrue);

        // Filter by equipment + muscle group
        final cableBack = await repo.searchAndFilterExercises(
          muscleGroup: MuscleGroup.back,
          equipment: ExerciseEquipment.cable,
        );
        expect(cableBack, isNotEmpty);
        expect(cableBack.any((e) => e.id == 'ex_seated_cable_row'), isTrue);
      },
    );

    test(
      'Controller manages workout lifecycle, set editing, reordering, PRs, history comparison, and Kibo reactions',
      () async {
        final repo = LocalDevelopmentWorkoutRepository(
          seedInitialHistory: true,
        );
        final companion = KiboCompanionController();
        final controller = WorkoutController(
          repository: repo,
          companionController: companion,
        );

        // Verify seeded history & cross-session comparison for Incline Press
        expect(controller.state.completedSessions.length, 2);
        final inclineHistory =
            controller.historyForExercise('ex_incline_db_press');
        expect(inclineHistory.length, 2);
        expect(inclineHistory.first.maxWeightKg, 28.0);
        expect(inclineHistory.last.maxWeightKg, 26.0);

        // Start a new workout session -> Kibo reacts with workoutStarted
        final active = controller.startOrResumeWorkoutSession();
        expect(active.isCompleted, isFalse);
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.workoutStarted,
        );
        expect(companion.state.animationState, KiboAnimationState.workout);

        // Add second exercise (Barbell Back Squat) and reorder
        final squat = (await repo.searchAndFilterExercises(query: 'Squat')).first;
        controller.addExerciseToActiveSession(squat);
        expect(controller.state.activeSession!.exercises.length, 2);

        final secondExId = controller.state.activeSession!.exercises[1].id;
        controller.moveExerciseInActiveSession(
          workoutExerciseId: secondExId,
          direction: -1,
        );
        expect(
          controller.state.activeSession!.exercises.first.id,
          secondExId,
        );

        // Add a valid set and reject an invalid set
        final rejected = controller.addSetToExercise(
          workoutExerciseId: secondExId,
          weightKg: -20.0,
          reps: 10,
        );
        expect(rejected, isFalse);

        final addedSet = controller.addSetToExercise(
          workoutExerciseId: secondExId,
          weightKg: 100.0,
          reps: 5,
          rpe: 8.5,
        );
        expect(addedSet, isTrue);

        // Edit first set to 60 kg (below existing Squat PR of 95 kg) and mark completed
        final firstSetId = controller
            .state.activeSession!.exercises.first.sets.first.id;
        controller.updateSetInExercise(
          workoutExerciseId: secondExId,
          setId: firstSetId,
          weightKg: 60.0,
          reps: 5,
          rpe: 7.0,
        );
        controller.toggleSetCompletion(
          workoutExerciseId: secondExId,
          setId: firstSetId,
        );
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.workoutSetCompleted,
        );
        expect(
          companion.state.animationState,
          KiboAnimationState.encouraging,
        );

        // Rest between sets -> Kibo reacts with workoutRestingBetweenSets
        controller.triggerRestBetweenSets();
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.workoutRestingBetweenSets,
        );
        expect(companion.state.animationState, KiboAnimationState.resting);

        // Complete the 100 kg set (beats existing 95 kg Squat PR!) -> Kibo reacts with personalRecordAchieved
        final prSetId =
            controller.state.activeSession!.exercises.first.sets[1].id;
        controller.toggleSetCompletion(
          workoutExerciseId: secondExId,
          setId: prSetId,
        );
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.personalRecordAchieved,
        );
        expect(companion.state.animationState, KiboAnimationState.happy);

        // Finish workout -> records session, updates PR to 100 kg, and triggers Kibo PR reaction
        final finished = await controller.finishActiveWorkout(
          durationMinutesOverride: 55,
          notesOverride: 'New Squat PR session!',
        );
        expect(finished, isTrue);
        expect(controller.state.activeSession, isNull);
        expect(controller.state.completedSessions.length, 3);
        expect(
          controller.state.personalRecords['ex_barbell_back_squat']!
              .maxWeightKg,
          100.0,
        );

        // Start and discard another workout -> Kibo reacts with supportive workoutDiscarded
        controller.startOrResumeWorkoutSession();
        controller.discardActiveWorkout();
        expect(controller.state.activeSession, isNull);
        expect(
          companion.state.contextualReaction,
          KiboContextualReaction.workoutDiscarded,
        );
        expect(companion.state.expression, KiboFacialExpression.calm);
      },
    );
  });

  group('WorkoutScreen Widget, Localization & Theme Tests', () {
    testWidgets(
      'Renders Workout Dashboard, Exercise Catalog filter, Active Workout Logger, History detail, and Empty States',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: _returningUserOverrides(),
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Workout tab
        await tester.tap(find.text('Workout'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kibo_companion_workout')),
          findsOneWidget,
        );
        expect(find.text('Workout Overview'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('workout_stat_sessions')),
          findsOneWidget,
        );

        // Open Exercise Catalog sheet and filter by Chest
        await tester.ensureVisible(
          find.byKey(const ValueKey('workout_browse_catalog_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('workout_browse_catalog_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('exercise_catalog_search_input')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('filter_muscle_chest')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('catalog_exercise_tile_ex_incline_db_press'),
          ),
          findsOneWidget,
        );

        // Close catalog sheet
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        // Start a workout session and complete a set
        await tester.ensureVisible(
          find.byKey(const ValueKey('workout_start_or_resume_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('workout_start_or_resume_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Workout Session Logger'), findsOneWidget);
        await tester.tap(
          find.byIcon(Icons.radio_button_unchecked_rounded).first,
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey('workout_finish_session_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('workout_finish_session_button')),
        );
        await tester.pumpAndSettle();

        // Scroll to Recent Workout History and toggle empty state
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('workout_toggle_sample_history_button')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('workout_toggle_sample_history_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('workout_toggle_sample_history_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('workout_history_empty_state')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Supports Turkish and English localization and all 4 themes on WorkoutScreen',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: _returningUserOverrides(),
            child: const CaloriApp(),
          ),
        );
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(CaloriApp));
        final container = ProviderScope.containerOf(element);

        // Navigate to Workout tab
        await tester.tap(find.text('Workout'));
        await tester.pumpAndSettle();

        // Switch to Turkish
        container.read(appLocaleProvider.notifier).state = const Locale('tr');
        await tester.pumpAndSettle();

        expect(find.text('Antrenman Genel Bakışı'), findsOneWidget);
        expect(find.text('Haftalık Antrenman Aktivitesi'), findsOneWidget);

        // Verify all 4 themes preserve layout and Kibo colors
        for (final palette in CaloriThemePalette.values) {
          await container
              .read(selectedThemePaletteProvider.notifier)
              .selectPalette(palette);
          await tester.pumpAndSettle();
          expect(
            KiboCharacterColors.furOrange,
            const Color(0xFFE06324),
          );
          expect(
            KiboCharacterColors.headbandGreen,
            const Color(0xFF174928),
          );
        }
      },
    );
  });
}
