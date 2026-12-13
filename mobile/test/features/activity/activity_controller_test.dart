import 'package:flutter_test/flutter_test.dart';
import 'package:calori_mobile/features/activity/application/activity_controller.dart';
import 'package:calori_mobile/features/activity/domain/activity_models.dart';
import 'package:calori_mobile/features/activity/domain/activity_repository.dart';

void main() {
  group('ActivityController Unit Tests', () {
    late LocalDevelopmentActivityRepository repository;
    late ActivityController controller;

    setUp(() {
      repository = LocalDevelopmentActivityRepository(seedInitialData: false);
      controller = ActivityController(
        repository: repository,
        initialDateKey: '2026-06-10',
      );
    });

    test('Initial state is initialized with selectedDateKey and empty activities', () {
      expect(controller.state.selectedDateKey, '2026-06-10');
      expect(controller.state.activities, isEmpty);
      expect(controller.state.totalDurationMinutes, 0);
      expect(controller.state.errorMessage, isNull);
    });

    test('Creating activities updates state and computes category durations correctly', () async {
      // 1. Walking activity (30m)
      await controller.createActivity(
        category: ActivityCategory.walking,
        activityLabel: 'Morning Walk',
        durationMinutes: 30,
      );

      // 2. Cardio activity (45m)
      await controller.createActivity(
        category: ActivityCategory.cardio,
        sportCode: 'running',
        activityLabel: '5k Run',
        durationMinutes: 45,
        grossEnergyKcal: 350.0,
      );

      // 3. Resistance activity (40m)
      await controller.createActivity(
        category: ActivityCategory.resistance,
        activityLabel: 'Upper Body Workout',
        durationMinutes: 40,
      );

      // 4. Sport activity (60m)
      await controller.createActivity(
        category: ActivityCategory.sport,
        sportCode: 'basketball',
        activityLabel: 'Evening Match',
        durationMinutes: 60,
      );

      expect(controller.state.activities.length, 4);
      expect(controller.state.totalDurationMinutes, 175);
      expect(controller.state.walkingMinutes, 30);
      expect(controller.state.cardioMinutes, 45);
      expect(controller.state.resistanceMinutes, 40);
      expect(controller.state.sportMinutes, 60);
      expect(controller.state.otherMinutes, 0);
    });

    test('selectDate switches active date and loads corresponding activities', () async {
      // Create activity on 2026-06-10
      await controller.createActivity(
        category: ActivityCategory.walking,
        activityLabel: 'Walk on 10th',
        durationMinutes: 25,
        dateKey: '2026-06-10',
      );

      // Create activity on 2026-06-11
      await controller.createActivity(
        category: ActivityCategory.cardio,
        activityLabel: 'Run on 11th',
        durationMinutes: 50,
        dateKey: '2026-06-11',
      );

      // Switch to 2026-06-11
      await controller.selectDate('2026-06-11');
      expect(controller.state.selectedDateKey, '2026-06-11');
      expect(controller.state.activities.length, 1);
      expect(controller.state.activities[0].activityLabel, 'Run on 11th');
      expect(controller.state.totalDurationMinutes, 50);

      // Switch back to 2026-06-10
      await controller.selectDate('2026-06-10');
      expect(controller.state.selectedDateKey, '2026-06-10');
      expect(controller.state.activities.length, 1);
      expect(controller.state.activities[0].activityLabel, 'Walk on 10th');
      expect(controller.state.totalDurationMinutes, 25);
    });

    test('Updating activity modifies entry and updates totals', () async {
      final act = await controller.createActivity(
        category: ActivityCategory.walking,
        activityLabel: 'Short Walk',
        durationMinutes: 15,
      );

      final updated = act.copyWith(
        durationMinutes: 45,
        activityLabel: 'Long Power Walk',
      );
      await controller.updateActivity(updated);

      expect(controller.state.activities.length, 1);
      expect(controller.state.activities[0].activityLabel, 'Long Power Walk');
      expect(controller.state.totalDurationMinutes, 45);
    });

    test('Deleting activity removes entry and updates totals', () async {
      final act = await controller.createActivity(
        category: ActivityCategory.walking,
        activityLabel: 'Temporary Walk',
        durationMinutes: 20,
      );
      expect(controller.state.activities.length, 1);

      await controller.deleteActivity(act.id);
      expect(controller.state.activities, isEmpty);
      expect(controller.state.totalDurationMinutes, 0);
    });
  });
}
