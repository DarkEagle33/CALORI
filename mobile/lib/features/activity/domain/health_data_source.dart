import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';

/// Pure scientific estimator for walking calories and duration when only
/// step counts and/or walking distance are available from device sensors.
class WalkingCalorieEstimator {
  const WalkingCalorieEstimator._();

  static const double defaultWeightKg = 70.0;

  /// Estimates net active walking calories burned (kcal).
  ///
  /// Uses distance when available (`distanceKm * weightKg * 0.72`), otherwise
  /// falls back to step-based estimation (`steps * weightKg * 0.00057`).
  static double estimateCaloriesKcal({
    required int steps,
    double? distanceMeters,
    double? weightKg,
  }) {
    if (steps <= 0 && (distanceMeters == null || distanceMeters <= 0)) {
      return 0.0;
    }
    final effectiveWeight =
        (weightKg != null && weightKg > 20 && weightKg < 300)
            ? weightKg
            : defaultWeightKg;

    if (distanceMeters != null && distanceMeters > 0) {
      final distanceKm = distanceMeters / 1000.0;
      return double.parse((distanceKm * effectiveWeight * 0.72).toStringAsFixed(1));
    }

    return double.parse((steps * effectiveWeight * 0.00057).toStringAsFixed(1));
  }

  /// Estimates active walking duration in minutes (~100 steps/min cadence).
  static int estimateWalkingMinutes({
    required int steps,
    double? distanceMeters,
  }) {
    if (steps <= 0 && (distanceMeters == null || distanceMeters <= 0)) {
      return 0;
    }
    if (steps > 0) {
      return (steps / 100.0).round().clamp(1, 1440);
    }
    // ~80 meters per minute walking pace fallback
    return (distanceMeters! / 80.0).round().clamp(1, 1440);
  }
}

/// Persisted snapshot of synced health metrics for a single calendar date (`YYYY-MM-DD`).
@immutable
class DailyHealthSnapshot {
  const DailyHealthSnapshot({
    required this.dateKey,
    required this.steps,
    required this.distanceMeters,
    required this.caloriesKcal,
    required this.estimatedWalkingMinutes,
    required this.source,
    required this.originPackage,
    required this.isCalorieEstimated,
    required this.lastSyncedIso,
  });

  final String dateKey;
  final int steps;
  final double distanceMeters;
  final double caloriesKcal;
  final int estimatedWalkingMinutes;
  final String source; // 'health_connect' | 'apple_health'
  final String originPackage;
  final bool isCalorieEstimated;
  final String lastSyncedIso;

  double get distanceKm => distanceMeters / 1000.0;

  bool get hasSyncableActivity => steps > 0 || caloriesKcal > 0;

  String get externalSyncId => 'daily_walk_$dateKey';

  Map<String, dynamic> toJson() {
    return {
      'date_key': dateKey,
      'steps': steps,
      'distance_meters': distanceMeters,
      'calories_kcal': caloriesKcal,
      'estimated_walking_minutes': estimatedWalkingMinutes,
      'source': source,
      'origin_package': originPackage,
      'is_calorie_estimated': isCalorieEstimated,
      'last_synced_iso': lastSyncedIso,
    };
  }

  factory DailyHealthSnapshot.fromJson(Map<String, dynamic> json) {
    return DailyHealthSnapshot(
      dateKey: json['date_key']?.toString() ?? '',
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distance_meters'] as num?)?.toDouble() ?? 0.0,
      caloriesKcal: (json['calories_kcal'] as num?)?.toDouble() ?? 0.0,
      estimatedWalkingMinutes:
          (json['estimated_walking_minutes'] as num?)?.toInt() ?? 0,
      source: json['source']?.toString() ?? 'health_connect',
      originPackage: json['origin_package']?.toString() ?? '',
      isCalorieEstimated: json['is_calorie_estimated'] == true,
      lastSyncedIso: json['last_synced_iso']?.toString() ?? '',
    );
  }
}

enum HealthSyncFailureReason {
  unavailable,
  permissionDenied,
  queryFailed,
}

@immutable
class HealthDataReadResult {
  const HealthDataReadResult.success(this.snapshot)
      : failureReason = null,
        errorMessage = null,
        outOfRetentionWindow = false;

  const HealthDataReadResult.outOfRetentionWindow()
      : snapshot = null,
        failureReason = null,
        errorMessage = null,
        outOfRetentionWindow = true;

  const HealthDataReadResult.failure(
    this.failureReason, {
    this.errorMessage,
  })  : snapshot = null,
        outOfRetentionWindow = false;

  final DailyHealthSnapshot? snapshot;
  final HealthSyncFailureReason? failureReason;
  final String? errorMessage;
  final bool outOfRetentionWindow;

  bool get isSuccess => snapshot != null;
}

/// Platform-agnostic contract for reading daily steps, distance, and active calories.
abstract class HealthDataSource {
  String get sourceCode;
  String get originPackage;
  String displayName({required bool isTr});

  Future<bool> isAvailable();
  Future<bool> requestPermissions();
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  });
}

/// Computes the local `[start, end]` interval for a `YYYY-MM-DD` date key.
({DateTime start, DateTime end}) resolveDayInterval(String dateKey) {
  final parsed = DateTime.tryParse(dateKey) ?? DateTime.now();
  final start = DateTime(parsed.year, parsed.month, parsed.day);
  final now = DateTime.now();
  final isToday =
      parsed.year == now.year && parsed.month == now.month && parsed.day == now.day;
  final end = isToday
      ? now
      : DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
  return (start: start, end: end);
}

/// Android Google Health Connect implementation backed by the `health` package.
class AndroidHealthConnectDataSource implements HealthDataSource {
  AndroidHealthConnectDataSource({Health? health}) : _health = health ?? Health();

  final Health _health;
  bool _configured = false;

  static const _readTypes = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.DISTANCE_DELTA,
  ];

  static const _readPermissions = <HealthDataAccess>[
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  @override
  String get sourceCode => 'health_connect';

  @override
  String get originPackage => 'com.google.android.apps.healthdata';

  @override
  String displayName({required bool isTr}) => 'Google Health Connect';

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<bool> isAvailable() async {
    try {
      await _ensureConfigured();
      return await _health.isHealthConnectAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      await _ensureConfigured();
      final available = await _health.isHealthConnectAvailable();
      if (!available) return false;
      final alreadyGranted = await _health.hasPermissions(
        _readTypes,
        permissions: _readPermissions,
      );
      if (alreadyGranted == true) return true;
      return await _health.requestAuthorization(
        _readTypes,
        permissions: _readPermissions,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  }) async {
    try {
      await _ensureConfigured();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        return const HealthDataReadResult.failure(
          HealthSyncFailureReason.unavailable,
          errorMessage: 'Google Health Connect is not installed or unavailable.',
        );
      }

      final interval = resolveDayInterval(dateKey);
      final steps = await _health.getTotalStepsInInterval(
        interval.start,
        interval.end,
      );

      final points = await _health.getHealthDataFromTypes(
        types: const [
          HealthDataType.ACTIVE_ENERGY_BURNED,
          HealthDataType.DISTANCE_DELTA,
        ],
        startTime: interval.start,
        endTime: interval.end,
      );

      final deduped = _health.removeDuplicates(points);
      double activeKcal = 0.0;
      double distanceMeters = 0.0;

      for (final point in deduped) {
        final value = point.value;
        if (value is NumericHealthValue) {
          final numVal = value.numericValue.toDouble();
          if (point.type == HealthDataType.ACTIVE_ENERGY_BURNED) {
            activeKcal += numVal;
          } else if (point.type == HealthDataType.DISTANCE_DELTA) {
            distanceMeters += numVal;
          }
        }
      }

      bool isEstimated = false;
      double finalKcal = double.parse(activeKcal.toStringAsFixed(1));
      if (finalKcal <= 0 && (steps > 0 || distanceMeters > 0)) {
        finalKcal = WalkingCalorieEstimator.estimateCaloriesKcal(
          steps: steps,
          distanceMeters: distanceMeters > 0 ? distanceMeters : null,
          weightKg: userWeightKg,
        );
        isEstimated = true;
      }

      final estimatedMinutes = WalkingCalorieEstimator.estimateWalkingMinutes(
        steps: steps,
        distanceMeters: distanceMeters > 0 ? distanceMeters : null,
      );

      return HealthDataReadResult.success(
        DailyHealthSnapshot(
          dateKey: dateKey,
          steps: steps < 0 ? 0 : steps,
          distanceMeters: distanceMeters < 0 ? 0.0 : distanceMeters,
          caloriesKcal: finalKcal < 0 ? 0.0 : finalKcal,
          estimatedWalkingMinutes: estimatedMinutes,
          source: sourceCode,
          originPackage: originPackage,
          isCalorieEstimated: isEstimated,
          lastSyncedIso: DateTime.now().toIso8601String(),
        ),
      );
    } catch (e) {
      return HealthDataReadResult.failure(
        HealthSyncFailureReason.queryFailed,
        errorMessage: e.toString(),
      );
    }
  }
}

/// iOS CoreMotion (`CMPedometer`) implementation via native Swift MethodChannel.
///
/// Works without a paid Apple Developer HealthKit entitlement (Sideloadly / AltStore safe).
class IosCoreMotionDataSource implements HealthDataSource {
  IosCoreMotionDataSource({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.calori.app/ios_motion');

  final MethodChannel _channel;

  @override
  String get sourceCode => 'apple_health';

  @override
  String get originPackage => 'com.apple.CoreMotion';

  @override
  String displayName({required bool isTr}) =>
      isTr ? 'Apple Hareket & Fitness' : 'Apple Motion & Fitness';

  @override
  Future<bool> isAvailable() async {
    try {
      final result = await _channel.invokeMethod<bool>('isAvailable');
      return result == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    // CoreMotion prompts the user automatically on the first CMPedometer query.
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final res = await readDay(dateKey: todayKey);
    return res.isSuccess;
  }

  @override
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  }) async {
    final interval = resolveDayInterval(dateKey);
    final now = DateTime.now();
    // Apple CMPedometer retains hardware step history for the last 7 days.
    if (now.difference(interval.start).inDays > 7) {
      return const HealthDataReadResult.outOfRetentionWindow();
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'queryDay',
        <String, dynamic>{
          'startMs': interval.start.millisecondsSinceEpoch,
          'endMs': interval.end.millisecondsSinceEpoch,
        },
      );
      if (raw == null) {
        return const HealthDataReadResult.failure(
          HealthSyncFailureReason.queryFailed,
          errorMessage: 'No pedometer data returned.',
        );
      }

      final steps = ((raw['steps'] as num?)?.toInt() ?? 0).clamp(0, 500000);
      final distanceMeters =
          ((raw['distanceMeters'] as num?)?.toDouble() ?? 0.0)
              .clamp(0.0, 500000.0);

      final kcal = WalkingCalorieEstimator.estimateCaloriesKcal(
        steps: steps,
        distanceMeters: distanceMeters > 0 ? distanceMeters : null,
        weightKg: userWeightKg,
      );
      final minutes = WalkingCalorieEstimator.estimateWalkingMinutes(
        steps: steps,
        distanceMeters: distanceMeters > 0 ? distanceMeters : null,
      );

      return HealthDataReadResult.success(
        DailyHealthSnapshot(
          dateKey: dateKey,
          steps: steps,
          distanceMeters: distanceMeters,
          caloriesKcal: kcal,
          estimatedWalkingMinutes: minutes,
          source: sourceCode,
          originPackage: originPackage,
          isCalorieEstimated: true,
          lastSyncedIso: DateTime.now().toIso8601String(),
        ),
      );
    } on PlatformException catch (e) {
      if (e.code == 'PERMISSION_DENIED') {
        return HealthDataReadResult.failure(
          HealthSyncFailureReason.permissionDenied,
          errorMessage: e.message,
        );
      }
      if (e.code == 'UNAVAILABLE') {
        return HealthDataReadResult.failure(
          HealthSyncFailureReason.unavailable,
          errorMessage: e.message,
        );
      }
      return HealthDataReadResult.failure(
        HealthSyncFailureReason.queryFailed,
        errorMessage: e.message,
      );
    } catch (e) {
      return HealthDataReadResult.failure(
        HealthSyncFailureReason.queryFailed,
        errorMessage: e.toString(),
      );
    }
  }
}

/// Safe fallback for web/desktop environments where mobile health sensors do not exist.
class UnsupportedPlatformHealthDataSource implements HealthDataSource {
  const UnsupportedPlatformHealthDataSource();

  @override
  String get sourceCode => 'health_connect';

  @override
  String get originPackage => 'unsupported';

  @override
  String displayName({required bool isTr}) =>
      isTr ? 'Sağlık Sensörü' : 'Health Sync';

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> requestPermissions() async => false;

  @override
  Future<HealthDataReadResult> readDay({
    required String dateKey,
    double? userWeightKg,
  }) async {
    return const HealthDataReadResult.failure(
      HealthSyncFailureReason.unavailable,
      errorMessage: 'Health synchronization is only available on Android and iOS.',
    );
  }
}

/// Factory creating the appropriate [HealthDataSource] for the current runtime platform.
HealthDataSource createPlatformHealthDataSource() {
  if (kIsWeb) return const UnsupportedPlatformHealthDataSource();
  if (Platform.isAndroid) return AndroidHealthConnectDataSource();
  if (Platform.isIOS) return IosCoreMotionDataSource();
  return const UnsupportedPlatformHealthDataSource();
}
