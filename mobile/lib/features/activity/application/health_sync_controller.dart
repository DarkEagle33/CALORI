import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/network_providers.dart';
import '../domain/activity_models.dart';
import '../domain/health_data_source.dart';
import 'activity_controller.dart';

/// Persisted state for Android Health Connect & iOS CoreMotion (`CMPedometer`)
/// daily step & walking-calorie synchronization.
@immutable
class HealthSyncState {
  const HealthSyncState({
    this.isConnected = false,
    this.isSyncing = false,
    this.snapshotsByDate = const <String, DailyHealthSnapshot>{},
    this.lastSyncedIso,
    this.errorMessage,
  });

  final bool isConnected;
  final bool isSyncing;
  final Map<String, DailyHealthSnapshot> snapshotsByDate;
  final String? lastSyncedIso;
  final String? errorMessage;

  String get platformSourceName {
    if (!kIsWeb && Platform.isIOS) return 'Apple Motion & Fitness';
    return 'Google Health Connect';
  }

  String localizedPlatformSourceName({required bool isTr}) {
    if (!kIsWeb && Platform.isIOS) {
      return isTr ? 'Apple Hareket & Fitness' : 'Apple Motion & Fitness';
    }
    return 'Google Health Connect';
  }

  DailyHealthSnapshot? snapshotForDate(String dateKey) =>
      snapshotsByDate[dateKey];

  int get syncedStepsToday {
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    return snapshotsByDate[todayKey]?.steps ?? 0;
  }

  double get syncedCaloriesToday {
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    return snapshotsByDate[todayKey]?.caloriesKcal ?? 0.0;
  }

  HealthSyncState copyWith({
    bool? isConnected,
    bool? isSyncing,
    Map<String, DailyHealthSnapshot>? snapshotsByDate,
    String? lastSyncedIso,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HealthSyncState(
      isConnected: isConnected ?? this.isConnected,
      isSyncing: isSyncing ?? this.isSyncing,
      snapshotsByDate: snapshotsByDate ?? this.snapshotsByDate,
      lastSyncedIso: lastSyncedIso ?? this.lastSyncedIso,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

typedef HealthBackendPersistCallback = Future<void> Function(
  DailyHealthSnapshot snapshot,
);

class HealthSyncController extends StateNotifier<HealthSyncState> {
  HealthSyncController({
    required this.dataSource,
    this.onPersistSnapshot,
    DateTime Function()? nowProvider,
  })  : _now = nowProvider ?? DateTime.now,
        super(const HealthSyncState()) {
    _load();
  }

  final HealthDataSource dataSource;
  final HealthBackendPersistCallback? onPersistSnapshot;
  final DateTime Function() _now;

  static const _kConnected = 'calori_health_sync_connected_v1';
  static const _kLastIso = 'calori_health_sync_last_iso_v1';
  static const _kSnapshotsJson = 'calori_health_sync_snapshots_v2';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final connected = prefs.getBool(_kConnected) ?? false;
      final lastIso = prefs.getString(_kLastIso);
      final rawJson = prefs.getString(_kSnapshotsJson);

      final snapshots = <String, DailyHealthSnapshot>{};
      if (rawJson != null && rawJson.isNotEmpty) {
        final decoded = jsonDecode(rawJson);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              snapshots[entry.key] = DailyHealthSnapshot.fromJson(
                entry.value as Map<String, dynamic>,
              );
            }
          }
        }
      }

      if (mounted) {
        state = HealthSyncState(
          isConnected: connected,
          snapshotsByDate: Map.unmodifiable(snapshots),
          lastSyncedIso: lastIso,
        );
      }
    } catch (_) {}
  }

  Future<void> _saveToPrefs({
    required bool isConnected,
    required Map<String, DailyHealthSnapshot> snapshots,
    String? lastSyncedIso,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kConnected, isConnected);
      if (lastSyncedIso != null) {
        await prefs.setString(_kLastIso, lastSyncedIso);
      }
      final encoded = jsonEncode(
        snapshots.map((key, value) => MapEntry(key, value.toJson())),
      );
      await prefs.setString(_kSnapshotsJson, encoded);
    } catch (_) {}
  }

  /// Requests platform health permissions (if needed) and synchronizes [dateKey].
  ///
  /// When [dateKey] is today, also backfills yesterday's closed total so end-of-day
  /// steps and walking calories are never missed.
  Future<bool> connectAndSync({
    required String dateKey,
    double? userWeightKg,
    bool isTr = false,
  }) async {
    if (state.isSyncing) return false;
    state = state.copyWith(isSyncing: true, clearError: true);

    try {
      final available = await dataSource.isAvailable();
      if (!available) {
        if (!mounted) return false;
        state = state.copyWith(
          isSyncing: false,
          errorMessage: isTr
              ? '${dataSource.displayName(isTr: true)} bu cihazda kullanılamıyor veya yüklü değil.'
              : '${dataSource.displayName(isTr: false)} is not available or not installed on this device.',
        );
        return false;
      }

      final granted = await dataSource.requestPermissions();
      if (!granted) {
        if (!mounted) return false;
        state = state.copyWith(
          isSyncing: false,
          errorMessage: isTr
              ? 'Adım ve aktivite okuma izni verilmedi. Cihaz ayarlarından izin verebilirsiniz.'
              : 'Health & motion permission was not granted. You can enable it in device settings.',
        );
        return false;
      }

      final synced = await _syncInternal(
        dateKey: dateKey,
        userWeightKg: userWeightKg,
        markConnected: true,
        isTr: isTr,
      );
      return synced;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  /// Silently synchronizes [dateKey] if the user has already connected health sync.
  Future<bool> syncDateIfConnected({
    required String dateKey,
    double? userWeightKg,
    bool isTr = false,
  }) async {
    if (!state.isConnected || state.isSyncing) return false;
    state = state.copyWith(isSyncing: true, clearError: true);
    return _syncInternal(
      dateKey: dateKey,
      userWeightKg: userWeightKg,
      markConnected: true,
      isTr: isTr,
    );
  }

  Future<bool> _syncInternal({
    required String dateKey,
    double? userWeightKg,
    required bool markConnected,
    required bool isTr,
  }) async {
    try {
      final result = await dataSource.readDay(
        dateKey: dateKey,
        userWeightKg: userWeightKg,
      );

      if (result.outOfRetentionWindow) {
        if (!mounted) return false;
        state = state.copyWith(
          isConnected: markConnected ? true : state.isConnected,
          isSyncing: false,
          clearError: true,
        );
        return true;
      }

      if (!result.isSuccess) {
        if (!mounted) return false;
        final errText = switch (result.failureReason) {
          HealthSyncFailureReason.permissionDenied => isTr
              ? 'Sağlık/hareket izni reddedildi.'
              : 'Health/motion permission denied.',
          HealthSyncFailureReason.unavailable => isTr
              ? '${dataSource.displayName(isTr: true)} kullanılamıyor.'
              : '${dataSource.displayName(isTr: false)} is unavailable.',
          _ => result.errorMessage ??
              (isTr ? 'Senkronizasyon başarısız oldu.' : 'Synchronization failed.'),
        };
        state = state.copyWith(
          isSyncing: false,
          errorMessage: errText,
        );
        return false;
      }

      final updatedSnapshots =
          Map<String, DailyHealthSnapshot>.from(state.snapshotsByDate);
      final primarySnapshot = result.snapshot!;
      updatedSnapshots[dateKey] = primarySnapshot;

      // Backfill yesterday's final closed total when syncing today.
      final now = _now();
      final todayKey = now.toIso8601String().substring(0, 10);
      DailyHealthSnapshot? yesterdaySnapshot;
      if (dateKey == todayKey) {
        final yesterdayKey = now
            .subtract(const Duration(days: 1))
            .toIso8601String()
            .substring(0, 10);
        final yRes = await dataSource.readDay(
          dateKey: yesterdayKey,
          userWeightKg: userWeightKg,
        );
        if (yRes.isSuccess && yRes.snapshot != null) {
          yesterdaySnapshot = yRes.snapshot!;
          updatedSnapshots[yesterdayKey] = yesterdaySnapshot;
        }
      }

      final nowIso = now.toIso8601String();
      if (mounted) {
        state = state.copyWith(
          isConnected: markConnected ? true : state.isConnected,
          isSyncing: false,
          snapshotsByDate: Map.unmodifiable(updatedSnapshots),
          lastSyncedIso: nowIso,
          clearError: true,
        );
      }

      await _saveToPrefs(
        isConnected: markConnected ? true : state.isConnected,
        snapshots: updatedSnapshots,
        lastSyncedIso: nowIso,
      );

      // Persist syncable walking entries to backend (best-effort; never breaks local display).
      final persist = onPersistSnapshot;
      if (persist != null) {
        if (primarySnapshot.hasSyncableActivity) {
          try {
            await persist(primarySnapshot);
          } catch (_) {}
        }
        if (yesterdaySnapshot != null && yesterdaySnapshot.hasSyncableActivity) {
          try {
            await persist(yesterdaySnapshot);
          } catch (_) {}
        }
      }

      return true;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isSyncing: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  /// Disconnects health synchronization while retaining previously cached snapshots.
  Future<void> disconnect() async {
    state = state.copyWith(
      isConnected: false,
      isSyncing: false,
      clearError: true,
    );
    await _saveToPrefs(
      isConnected: false,
      snapshots: state.snapshotsByDate,
      lastSyncedIso: state.lastSyncedIso,
    );
  }
}

/// Builds a backend-ready [DailyActivity] from a [DailyHealthSnapshot].
DailyActivity buildSyncedWalkingActivity(DailyHealthSnapshot snapshot) {
  final duration = snapshot.estimatedWalkingMinutes.clamp(1, 1440);
  final label = snapshot.steps > 0
      ? 'Daily Walking • ${snapshot.steps} steps'
      : 'Daily Walking';
  return DailyActivity(
    id: '',
    userId: '',
    dateKey: snapshot.dateKey,
    category: ActivityCategory.walking,
    activityLabel: label,
    durationMinutes: duration,
    grossEnergyKcal: snapshot.caloriesKcal,
    source: snapshot.source,
    externalSyncId: snapshot.externalSyncId,
    externalOrigin: snapshot.originPackage,
  );
}

final healthDataSourceProvider = Provider<HealthDataSource>(
  (ref) => createPlatformHealthDataSource(),
);

final healthSyncProvider =
    StateNotifierProvider<HealthSyncController, HealthSyncState>((ref) {
  final dataSource = ref.watch(healthDataSourceProvider);
  final target = ref.watch(repositoryTargetTypeProvider);

  HealthBackendPersistCallback? persistCallback;
  if (target != RepositoryTargetType.unauthenticatedBlock) {
    final activityRepo = ref.watch(activityRepositoryProvider);
    persistCallback = (snapshot) async {
      await activityRepo.syncActivity(buildSyncedWalkingActivity(snapshot));
    };
  }

  return HealthSyncController(
    dataSource: dataSource,
    onPersistSnapshot: persistCallback,
  );
});
