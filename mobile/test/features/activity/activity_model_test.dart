import 'package:flutter_test/flutter_test.dart';
import 'package:calori_mobile/features/activity/domain/activity_models.dart';

void main() {
  group('DailyActivity Domain Model & Serialization Tests', () {
    test('ActivityCategory mappings and defaults', () {
      expect(ActivityCategory.fromStorageKey('walking'), ActivityCategory.walking);
      expect(ActivityCategory.fromStorageKey('cardio'), ActivityCategory.cardio);
      expect(ActivityCategory.fromStorageKey('resistance'), ActivityCategory.resistance);
      expect(ActivityCategory.fromStorageKey('sport'), ActivityCategory.sport);
      expect(ActivityCategory.fromStorageKey('other'), ActivityCategory.other);
      expect(ActivityCategory.fromStorageKey('unrecognized_key'), ActivityCategory.other);

      expect(ActivityCategory.walking.defaultLabelEn, 'Walking');
      expect(ActivityCategory.walking.defaultLabelTr, 'Yürüyüş');
    });

    test('DailyActivity round-trip JSON serialization', () {
      final now = DateTime.parse('2026-05-15T10:00:00.000Z');
      final end = DateTime.parse('2026-05-15T10:45:00.000Z');

      final activity = DailyActivity(
        id: 'act-1234',
        userId: 'user-5678',
        dateKey: '2026-05-15',
        category: ActivityCategory.cardio,
        sportCode: 'running',
        activityLabel: 'Morning 5k Run',
        durationMinutes: 45,
        startedAt: now,
        endedAt: end,
        grossEnergyKcal: 380.0,
        source: 'manual',
        dedupStatus: 'primary',
        createdAt: now,
        updatedAt: now,
      );

      final json = activity.toJson();
      expect(json['id'], 'act-1234');
      expect(json['user_id'], 'user-5678');
      expect(json['log_date'], '2026-05-15');
      expect(json['activity_category'], 'cardio');
      expect(json['sport_code'], 'running');
      expect(json['activity_label'], 'Morning 5k Run');
      expect(json['duration_minutes'], 45);
      expect(json['gross_energy_kcal'], 380.0);
      expect(json['source'], 'manual');

      final restored = DailyActivity.fromJson(json);
      expect(restored.id, activity.id);
      expect(restored.category, ActivityCategory.cardio);
      expect(restored.sportCode, 'running');
      expect(restored.durationMinutes, 45);
      expect(restored.grossEnergyKcal, 380.0);
    });

    test('DailyActivity toCreatePayload and toUpdatePayload', () {
      const activity = DailyActivity(
        id: 'act-test',
        userId: 'user-test',
        dateKey: '2026-05-16',
        category: ActivityCategory.walking,
        activityLabel: 'Evening Walk',
        durationMinutes: 30,
      );

      final createPayload = activity.toCreatePayload();
      expect(createPayload['log_date'], '2026-05-16');
      expect(createPayload['activity_category'], 'walking');
      expect(createPayload['activity_label'], 'Evening Walk');
      expect(createPayload['duration_minutes'], 30);
      expect(createPayload.containsKey('id'), isFalse);
      expect(createPayload.containsKey('user_id'), isFalse);

      final updatePayload = activity.toUpdatePayload();
      expect(updatePayload['log_date'], '2026-05-16');
      expect(updatePayload['activity_category'], 'walking');
      expect(updatePayload['duration_minutes'], 30);
    });

    test('DailyActivity copyWith modifications and clear operations', () {
      final original = DailyActivity(
        id: 'act-1',
        userId: 'u1',
        dateKey: '2026-05-10',
        category: ActivityCategory.sport,
        sportCode: 'basketball',
        activityLabel: 'Full Court Game',
        durationMinutes: 60,
        grossEnergyKcal: 450.0,
      );

      final modified = original.copyWith(
        durationMinutes: 75,
        activityLabel: 'Overtime Basketball Game',
      );
      expect(modified.durationMinutes, 75);
      expect(modified.activityLabel, 'Overtime Basketball Game');
      expect(modified.sportCode, 'basketball');

      final cleared = original.copyWith(
        clearSportCode: true,
        clearGrossEnergy: true,
      );
      expect(cleared.sportCode, isNull);
      expect(cleared.grossEnergyKcal, isNull);
    });

    test('DailyActivity.fromJson parses Pydantic Decimal string gross_energy_kcal', () {
      final parsed = DailyActivity.fromJson({
        'id': 'act-sync-1',
        'user_id': 'u1',
        'log_date': '2026-12-18',
        'activity_category': 'walking',
        'activity_label': 'Daily Walking • 408 steps',
        'duration_minutes': 4,
        'gross_energy_kcal': '20.00',
        'source': 'apple_health',
        'external_sync_id': 'daily_walk_2026-12-18',
        'external_origin': 'com.apple.CoreMotion',
      });

      expect(parsed.grossEnergyKcal, 20.0);
      expect(parsed.durationMinutes, 4);
      expect(parsed.externalSyncId, 'daily_walk_2026-12-18');
    });
  });
}
