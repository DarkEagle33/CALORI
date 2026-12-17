import 'package:flutter_test/flutter_test.dart';

import 'package:calori_mobile/core/notifications/local_notification_service.dart';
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

void main() {
  group('Superset, Custom Weight & Lock Screen Interactive Panel', () {
    test(
      'starts program with custom targetWeightKg, syncs Superset pairs as 1 set, and auto-advances Lock Screen panel',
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

        const program = WorkoutProgram(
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

        controller.startWorkoutFromProgramDay(
          program: program,
          day: program.days.first,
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
  });
}
