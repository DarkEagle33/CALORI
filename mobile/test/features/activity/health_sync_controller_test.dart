import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calori_mobile/features/activity/application/health_sync_controller.dart';
import 'package:calori_mobile/features/activity/domain/activity_repository.dart';
import 'package:calori_mobile/features/activity/domain/health_data_source.dart';

class _FakeHealthDataSource implements HealthDataSource {
  _FakeHealthDataSource({
    this.permissionGranted = true,
    this.resultsByDate = const {},
    this.source = 'health_connect',
    this.origin = 'com.google.android.apps.healthdata',
  });

  bool permissionGranted;
  final Map<String, HealthDataReadResult> resultsByDate;
  final String source;
  final String origin;
  final List<String> queriedDates = [];

  @override
  String get sourceCode => source;

  @override
  String get originPackage => origin;

  @override
  String displayName({required bool isTr}) =>
      source == 'apple_health' ? 'Apple Motion & Fitness' : 'Google Health Connect';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> requestPermissions() async => permissionGranted;

  @override
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  }) async {
    queriedDates.add(dateKey);
    return resultsByDate[dateKey] ??
        HealthDataReadResult.success(
          DailyHealthSnapshot(
            dateKey: dateKey,
            steps: 0,
            distanceMeters: 0,
            caloriesKcal: 0,
            estimatedWalkingMinutes: 0,
            source: sourceCode,
            originPackage: originPackage,
            isCalorieEstimated: false,
            lastSyncedIso: DateTime(2026, 12, 18, 18, 0).toIso8601String(),
          ),
        );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('WalkingCalorieEstimator', () {
    test('calculates calories from distance and body weight when distance is known', () {
      // 5 km * 80 kg * 0.72 = 288.0 kcal
      final kcal = WalkingCalorieEstimator.estimateCaloriesKcal(
        steps: 6500,
        distanceMeters: 5000,
        weightKg: 80,
      );
      expect(kcal, closeTo(288.0, 0.1));
    });

    test('falls back to steps and default 70 kg when distance and weight are absent', () {
      // 10000 * 70 * 0.00057 = 399.0 kcal
      final kcal = WalkingCalorieEstimator.estimateCaloriesKcal(steps: 10000);
      expect(kcal, closeTo(399.0, 0.1));
    });

    test('returns zero for zero steps and zero distance', () {
      expect(WalkingCalorieEstimator.estimateCaloriesKcal(steps: 0), 0.0);
      expect(WalkingCalorieEstimator.estimateWalkingMinutes(steps: 0), 0);
    });
  });

  group('HealthSyncController', () {
    test('connectAndSync fetches today + yesterday, caches locally, and upserts to repository', () async {
      final repo = LocalDevelopmentActivityRepository(seedInitialData: false);
      final fixedNow = DateTime(2026, 12, 18, 20, 30);
      const todayKey = '2026-12-18';
      const yesterdayKey = '2026-12-17';

      final fakeSource = _FakeHealthDataSource(
        resultsByDate: {
          todayKey: HealthDataReadResult.success(
            DailyHealthSnapshot(
              dateKey: todayKey,
              steps: 8420,
              distanceMeters: 6300,
              caloriesKcal: 345.5,
              estimatedWalkingMinutes: 84,
              source: 'health_connect',
              originPackage: 'com.google.android.apps.healthdata',
              isCalorieEstimated: false,
              lastSyncedIso: fixedNow.toIso8601String(),
            ),
          ),
          yesterdayKey: HealthDataReadResult.success(
            DailyHealthSnapshot(
              dateKey: yesterdayKey,
              steps: 10200,
              distanceMeters: 7800,
              caloriesKcal: 420.0,
              estimatedWalkingMinutes: 102,
              source: 'health_connect',
              originPackage: 'com.google.android.apps.healthdata',
              isCalorieEstimated: false,
              lastSyncedIso: fixedNow.toIso8601String(),
            ),
          ),
        },
      );

      final controller = HealthSyncController(
        dataSource: fakeSource,
        nowProvider: () => fixedNow,
        onPersistSnapshot: (snap) async {
          await repo.syncActivity(buildSyncedWalkingActivity(snap));
        },
      );

      final ok = await controller.connectAndSync(dateKey: todayKey, userWeightKg: 75);
      expect(ok, isTrue);
      expect(controller.state.isConnected, isTrue);
      expect(controller.state.snapshotForDate(todayKey)?.steps, 8420);
      expect(controller.state.snapshotForDate(todayKey)?.caloriesKcal, 345.5);
      expect(controller.state.snapshotForDate(yesterdayKey)?.steps, 10200);

      // Verify backend repository received idempotent walking activities
      final todayActivities = await repo.getActivities(dateKey: todayKey);
      expect(todayActivities.length, 1);
      expect(todayActivities.first.source, 'health_connect');
      expect(todayActivities.first.externalSyncId, 'daily_walk_$todayKey');
      expect(todayActivities.first.grossEnergyKcal, 345.5);

      // Syncing again must update in-place without duplicating
      await controller.syncDateIfConnected(dateKey: todayKey, userWeightKg: 75);
      final afterResync = await repo.getActivities(dateKey: todayKey);
      expect(afterResync.length, 1);
    });

    test('skips backend upsert when steps and calories are both zero', () async {
      var persistedCount = 0;
      const todayKey = '2026-12-18';
      final fakeSource = _FakeHealthDataSource();

      final controller = HealthSyncController(
        dataSource: fakeSource,
        nowProvider: () => DateTime(2026, 12, 18, 9, 0),
        onPersistSnapshot: (_) async {
          persistedCount++;
        },
      );

      final ok = await controller.connectAndSync(dateKey: todayKey);
      expect(ok, isTrue);
      expect(controller.state.snapshotForDate(todayKey)?.steps, 0);
      expect(persistedCount, 0);
    });

    test('sets error message cleanly when permission is denied', () async {
      final fakeSource = _FakeHealthDataSource(permissionGranted: false);
      final controller = HealthSyncController(dataSource: fakeSource);

      final ok = await controller.connectAndSync(
        dateKey: '2026-12-18',
        isTr: true,
      );
      expect(ok, isFalse);
      expect(controller.state.isConnected, isFalse);
      expect(controller.state.errorMessage, isNotNull);
    });

    test('preserves cached snapshot when iOS retention window (>7 days) is exceeded', () async {
      const oldDate = '2026-12-01';
      final cachedSnapshot = DailyHealthSnapshot(
        dateKey: oldDate,
        steps: 6500,
        distanceMeters: 4800,
        caloriesKcal: 250.0,
        estimatedWalkingMinutes: 65,
        source: 'apple_health',
        originPackage: 'com.apple.CoreMotion',
        isCalorieEstimated: true,
        lastSyncedIso: '2026-12-01T22:00:00.000',
      );

      final fakeSource = _FakeHealthDataSource(
        source: 'apple_health',
        origin: 'com.apple.CoreMotion',
        resultsByDate: {
          oldDate: const HealthDataReadResult.outOfRetentionWindow(),
        },
      );

      final controller = HealthSyncController(
        dataSource: fakeSource,
        nowProvider: () => DateTime(2026, 12, 18, 12, 0),
      );
      // Seed state as connected with a previously cached snapshot
      controller.state = HealthSyncState(
        isConnected: true,
        snapshotsByDate: {oldDate: cachedSnapshot},
      );

      final ok = await controller.syncDateIfConnected(dateKey: oldDate);
      expect(ok, isTrue);
      expect(controller.state.snapshotForDate(oldDate)?.steps, 6500);
      expect(controller.state.snapshotForDate(oldDate)?.caloriesKcal, 250.0);
    });
  });
}
