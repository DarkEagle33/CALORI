import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted state for Apple Health (iOS) / Health Connect (Android)
/// step & active-minute synchronization.
@immutable
class HealthSyncState {
  const HealthSyncState({
    this.isConnected = false,
    this.syncedStepsToday = 0,
    this.lastSyncedIso,
  });

  final bool isConnected;
  final int syncedStepsToday;
  final String? lastSyncedIso;

  String get platformSourceName {
    if (!kIsWeb && Platform.isIOS) return 'Apple Health';
    return 'Health Connect';
  }

  HealthSyncState copyWith({
    bool? isConnected,
    int? syncedStepsToday,
    String? lastSyncedIso,
  }) {
    return HealthSyncState(
      isConnected: isConnected ?? this.isConnected,
      syncedStepsToday: syncedStepsToday ?? this.syncedStepsToday,
      lastSyncedIso: lastSyncedIso ?? this.lastSyncedIso,
    );
  }
}

class HealthSyncController extends StateNotifier<HealthSyncState> {
  HealthSyncController() : super(const HealthSyncState()) {
    _load();
  }

  static const _kConnected = 'calori_health_sync_connected_v1';
  static const _kSteps = 'calori_health_sync_steps_v1';
  static const _kLastIso = 'calori_health_sync_last_iso_v1';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final connected = prefs.getBool(_kConnected) ?? false;
      final steps = prefs.getInt(_kSteps) ?? 0;
      final lastIso = prefs.getString(_kLastIso);
      if (mounted) {
        state = HealthSyncState(
          isConnected: connected,
          syncedStepsToday: steps,
          lastSyncedIso: lastIso,
        );
      }
    } catch (_) {}
  }

  Future<void> toggleConnection() async {
    final nextConnected = !state.isConnected;
    final nowIso = DateTime.now().toIso8601String();
    state = state.copyWith(
      isConnected: nextConnected,
      lastSyncedIso: nextConnected ? nowIso : state.lastSyncedIso,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kConnected, nextConnected);
      if (nextConnected) {
        await prefs.setString(_kLastIso, nowIso);
      }
    } catch (_) {}
  }

  Future<void> recordSyncedSteps(int steps) async {
    if (steps < 0) return;
    final nowIso = DateTime.now().toIso8601String();
    state = state.copyWith(
      isConnected: true,
      syncedStepsToday: steps,
      lastSyncedIso: nowIso,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kConnected, true);
      await prefs.setInt(_kSteps, steps);
      await prefs.setString(_kLastIso, nowIso);
    } catch (_) {}
  }
}

final healthSyncProvider =
    StateNotifierProvider<HealthSyncController, HealthSyncState>(
  (ref) => HealthSyncController(),
);
