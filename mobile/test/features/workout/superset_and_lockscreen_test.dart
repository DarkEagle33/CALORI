import 'package:flutter_test/flutter_test.dart';

import 'package:calori_mobile/core/notifications/local_notification_service.dart';
import 'package:calori_mobile/core/notifications/workout_live_activity_service.dart';
import 'package:calori_mobile/features/companion/application/companion_controller.dart';
import 'package:calori_mobile/features/profile/domain/profile_settings_models.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/workout_program_models.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';

class _FakeNotificationService implements LocalNotificationServicePort {
  final List<({String title, String body, bool isSuperset, int currentSet, int totalSets})>
      lockPanelUpdates = [];
  int cancelCount = 0;
  void Function(String actionId)? handler;

  @override
  void setWorkoutActionHandler(void Function(String actionId)? handler) {
    this.handler = handler;
  }

  @override
  Future<void> showActiveWorkoutLockPanel({
    required String title,
    required String body,
    required String languageCode,
    required bool isSuperset,
    required int currentSet,
    required int totalSets,
  }) async {
    lockPanelUpdates.add((
      title: title,
      body: body,
      isSuperset: isSuperset,
      currentSet: currentSet,
      totalSets: totalSets,
    ));
  }

  @override
  Future<void> cancelActiveWorkoutLockPanel() async {
    cancelCount += 1;
  }

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> syncHydrationSchedule({
    required bool enabled,
    required int startHour,
    required int endHour,
    required int intervalHours,
    required bool goalReachedToday,
    required bool muteWhenGoalReached,
    required String languageCode,
  }) async {}

  @override
  Future<void> syncPreferences(
    NotificationPreferences preferences, {
    required String languageCode,
  }) async {}
}

class _FakeLiveActivityService implements WorkoutLiveActivityPort {
  _FakeLiveActivityService({this.supported = true});

  final bool supported;
  final List<WorkoutLiveActivityState> updates = [];
  final List<String> pendingActions = [];
  int endCount = 0;
  void Function(String actionId)? handler;

  @override
  void setActionHandler(void Function(String actionId)? handler) {
    this.handler = handler;
  }

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> startOrUpdate(WorkoutLiveActivityState state) async {
    updates.add(state);
    return supported;
  }

  @override
  Future<void> end() async {
    endCount += 1;
  }

  @override
  Future<List<String>> consumePendingActions() async {
    final copy = List<String>.from(pendingActions);
    pendingActions.clear();
    return copy;
  }
}

void main() {
  const sampleProgram = WorkoutProgram(
    id: 'p_shoulder',
    nameTr: 'Omuz Günü',
    nameEn: 'Shoulder Day',
    descriptionTr: 'Süper setli omuz',
    descriptionEn: 'Superset shoulder',
    daysPerWeek: 1,
    levelTr: 'Özel',
    levelEn: 'Custom',
    isCustom: true,
    days: [
      WorkoutProgramDay(
        id: 'd1',
        nameTr: 'Omuz',
        nameEn: 'Shoulders',
        focusTr: 'Omuz',
        focusEn: 'Shoulders',
        estimatedMinutes: 45,
        exercises: [
          WorkoutProgramExercise(
            exerciseId: 'ex_db_lateral_raise',
            targetSets: 2,
            targetRepsMin: 10,
            targetRepsMax: 10,
            targetWeightKg: 10.0,
            supersetGroupId: 'ss_shoulder_1',
          ),
          WorkoutProgramExercise(
            exerciseId: 'ex_cable_front_raise',
            targetSets: 2,
            targetRepsMin: 10,
            targetRepsMax: 10,
            targetWeightKg: 15.0,
            supersetGroupId: 'ss_shoulder_1',
          ),
          WorkoutProgramExercise(
            exerciseId: 'ex_skull_crusher',
            targetSets: 2,
            targetRepsMin: 12,
            targetRepsMax: 12,
            targetWeightKg: 25.0,
          ),
        ],
      ),
    ],
  );

  group('Superset, Custom Weight & Lock Screen Interactive Panel', () {
    test(
      'starts program with custom targetWeightKg, syncs Superset pairs as 1 set, and auto-advances fallback Lock Screen panel',
      () {
        final repo = LocalDevelopmentWorkoutRepository(seedInitialHistory: false);
        final companion = KiboCompanionController();
        final fakeNotif = _FakeNotificationService();
        final controller = WorkoutController(
          repository: repo,
          companionController: companion,
          notificationService: fakeNotif,
        );
        addTearDown(controller.dispose);

        controller.startWorkoutFromProgramDay(
          program: sampleProgram,
          day: sampleProgram.days.first,
        );

        // Verify custom weights & superset group preserved
        final active = controller.state.activeSession!;
        expect(active.exercises, hasLength(3));
        expect(active.exercises[0].sets.first.weightKg, 10.0);
        expect(active.exercises[1].sets.first.weightKg, 15.0);
        expect(active.exercises[2].sets.first.weightKg, 25.0);
        expect(active.exercises[0].isSuperset, isTrue);
        expect(active.exercises[1].isSuperset, isTrue);

        // Lock screen panel should show Superset Set 1/2
        expect(fakeNotif.lockPanelUpdates.last.isSuperset, isTrue);
        expect(fakeNotif.lockPanelUpdates.last.currentSet, 1);
        expect(fakeNotif.lockPanelUpdates.last.totalSets, 2);

        // Simulate tapping "✓ Süper Seti Bitir" on Lock Screen -> completes Set 1 of BOTH paired exercises!
        fakeNotif.handler!(DeviceLocalNotificationService.actionCompleteSet);
        final afterSet1 = controller.state.activeSession!;
        expect(afterSet1.exercises[0].sets[0].isCompleted, isTrue);
        expect(afterSet1.exercises[1].sets[0].isCompleted, isTrue);
        expect(afterSet1.exercises[0].sets[1].isCompleted, isFalse);
        expect(fakeNotif.lockPanelUpdates.last.currentSet, 2);

        // Complete Set 2 of Superset -> auto-advances Lock Screen to Skull Crusher Set 1/2!
        fakeNotif.handler!(DeviceLocalNotificationService.actionCompleteSet);
        expect(fakeNotif.lockPanelUpdates.last.isSuperset, isFalse);
        expect(fakeNotif.lockPanelUpdates.last.title, contains('Skull Crusher'));
        expect(fakeNotif.lockPanelUpdates.last.currentSet, 1);

        // Discard workout cancels Lock Screen panel
        controller.discardActiveWorkout();
        expect(fakeNotif.cancelCount, greaterThanOrEqualTo(1));
      },
    );

    test(
      'syncs native iOS Live Activity for quick sessions, rest timer (+30s/skip), and replays queued actions on resume',
      () async {
        final repo = LocalDevelopmentWorkoutRepository(seedInitialHistory: false);
        final companion = KiboCompanionController();
        final fakeNotif = _FakeNotificationService();
        final fakeLive = _FakeLiveActivityService(supported: true);
        final controller = WorkoutController(
          repository: repo,
          companionController: companion,
          notificationService: fakeNotif,
          liveActivityService: fakeLive,
        );
        addTearDown(controller.dispose);

        // Quick custom workout MUST also start the Live Activity
        controller.startOrResumeWorkoutSession(
          titleTr: 'Göğüs Günü',
          titleEn: 'Push Day',
        );
        await Future<void>.delayed(Duration.zero);

        expect(fakeLive.updates, isNotEmpty);
        expect(fakeLive.updates.last.workoutTitle, 'Göğüs Günü');
        expect(fakeLive.updates.last.isResting, isFalse);
        expect(fakeNotif.lockPanelUpdates, isEmpty);

        // Start structured program -> completes superset set 1 -> triggers 90s rest countdown
        controller.startWorkoutFromProgramDay(
          program: sampleProgram,
          day: sampleProgram.days.first,
        );
        fakeLive.handler!(WorkoutLiveActivityPort.actionCompleteSet);
        await Future<void>.delayed(Duration.zero);

        expect(controller.state.isResting, isTrue);
        final restBeforeExtend = controller.state.restEndTime!;
        expect(fakeLive.updates.last.isResting, isTrue);
        expect(fakeLive.updates.last.completedSetsTotal, 2);
        expect(fakeLive.updates.last.plannedSetsTotal, 6);

        // Tap "+30sn" on Lock Screen
        fakeLive.handler!(WorkoutLiveActivityPort.actionRestAdd30);
        expect(
          controller.state.restEndTime!.isAfter(restBeforeExtend),
          isTrue,
        );

        // Tap "Dinlenmeyi Geç" on Lock Screen
        fakeLive.handler!(WorkoutLiveActivityPort.actionRestSkip);
        expect(controller.state.isResting, isFalse);
        expect(fakeLive.updates.last.isResting, isFalse);

        // Simulate action tapped while Flutter was suspended -> replayed on resume
        fakeLive.pendingActions.add(WorkoutLiveActivityPort.actionCompleteSet);
        await controller.syncPendingLockScreenActions();
        expect(fakeLive.updates.last.isSuperset, isFalse);
        expect(fakeLive.updates.last.exerciseTitle, contains('Skull Crusher'));

        // Ending workout ends Live Activity
        controller.discardActiveWorkout();
        expect(fakeLive.endCount, greaterThanOrEqualTo(1));
      },
    );

    test(
      'falls back to LocalNotificationService automatically when Live Activities are disabled',
      () async {
        final repo = LocalDevelopmentWorkoutRepository(seedInitialHistory: false);
        final companion = KiboCompanionController();
        final fakeNotif = _FakeNotificationService();
        final fakeLive = _FakeLiveActivityService(supported: false);
        final controller = WorkoutController(
          repository: repo,
          companionController: companion,
          notificationService: fakeNotif,
          liveActivityService: fakeLive,
        );
        addTearDown(controller.dispose);

        controller.startOrResumeWorkoutSession();
        await Future<void>.delayed(Duration.zero);

        expect(fakeLive.updates, hasLength(1));
        expect(fakeNotif.lockPanelUpdates, hasLength(1));
      },
    );
  });
}
