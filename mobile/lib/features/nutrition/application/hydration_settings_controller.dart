import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Customizable quick-add beverage container preset (e.g. cup, bottle, flask).
@immutable
class HydrationPreset {
  const HydrationPreset({
    required this.id,
    required this.labelTr,
    required this.labelEn,
    required this.amountMl,
    this.iconName = 'glass',
  });

  final String id;
  final String labelTr;
  final String labelEn;
  final int amountMl;
  final String iconName;

  String localizedLabel(String languageCode) =>
      languageCode == 'tr' ? labelTr : labelEn;

  Map<String, dynamic> toJson() => {
        'id': id,
        'labelTr': labelTr,
        'labelEn': labelEn,
        'amountMl': amountMl,
        'iconName': iconName,
      };

  factory HydrationPreset.fromJson(Map<String, dynamic> json) {
    return HydrationPreset(
      id: json['id'] as String? ?? 'preset_${json['amountMl'] ?? 250}',
      labelTr: json['labelTr'] as String? ?? 'Bardak',
      labelEn: json['labelEn'] as String? ?? 'Glass',
      amountMl: (json['amountMl'] as num?)?.toInt() ?? 250,
      iconName: json['iconName'] as String? ?? 'glass',
    );
  }
}

/// Intraday water intake log entry for history & undo.
@immutable
class HydrationLogEntry {
  const HydrationLogEntry({
    required this.amountMl,
    required this.timestampIso,
    this.label,
  });

  final int amountMl;
  final String timestampIso;
  final String? label;

  DateTime? get timestamp => DateTime.tryParse(timestampIso);

  Map<String, dynamic> toJson() => {
        'amountMl': amountMl,
        'timestampIso': timestampIso,
        if (label != null) 'label': label,
      };

  factory HydrationLogEntry.fromJson(Map<String, dynamic> json) {
    return HydrationLogEntry(
      amountMl: (json['amountMl'] as num?)?.toInt() ?? 250,
      timestampIso:
          json['timestampIso'] as String? ?? DateTime.now().toIso8601String(),
      label: json['label'] as String?,
    );
  }
}

/// Persisted customization state for daily water tracking, reminders, presets,
/// intraday log history, and goal-completion streak.
@immutable
class HydrationSettingsState {
  const HydrationSettingsState({
    this.isCustomTargetEnabled = false,
    this.customTargetMl = 2500,
    this.activeDayBoostEnabled = true,
    this.activeDayBoostMl = 500,
    this.presets = defaultPresets,
    this.remindersEnabled = false,
    this.reminderStartHour = 9,
    this.reminderEndHour = 22,
    this.reminderIntervalHours = 2,
    this.muteWhenGoalReached = true,
    this.completedDateKeys = const <String>[],
    this.dailyLogsByDate = const <String, List<HydrationLogEntry>>{},
  });

  static const List<HydrationPreset> defaultPresets = <HydrationPreset>[
    HydrationPreset(
      id: 'tea_glass',
      labelTr: 'Çay Bardağı',
      labelEn: 'Small Cup',
      amountMl: 150,
      iconName: 'cup',
    ),
    HydrationPreset(
      id: 'water_glass',
      labelTr: 'Su Bardağı',
      labelEn: 'Water Glass',
      amountMl: 250,
      iconName: 'glass',
    ),
    HydrationPreset(
      id: 'small_bottle',
      labelTr: 'Küçük Şişe',
      labelEn: 'Small Bottle',
      amountMl: 500,
      iconName: 'bottle',
    ),
    HydrationPreset(
      id: 'flask',
      labelTr: 'Matara',
      labelEn: 'Flask',
      amountMl: 750,
      iconName: 'flask',
    ),
  ];

  final bool isCustomTargetEnabled;
  final int customTargetMl;
  final bool activeDayBoostEnabled;
  final int activeDayBoostMl;
  final List<HydrationPreset> presets;
  final bool remindersEnabled;
  final int reminderStartHour;
  final int reminderEndHour;
  final int reminderIntervalHours;
  final bool muteWhenGoalReached;
  final List<String> completedDateKeys;
  final Map<String, List<HydrationLogEntry>> dailyLogsByDate;

  /// Computes the recommended automatic water target from body weight (~35 ml/kg),
  /// rounded to the nearest 50 ml and clamped to a safe range.
  static int recommendedTargetMlForWeight(double? weightKg) {
    if (weightKg == null || weightKg <= 0) {
      return 2500;
    }
    final raw = (weightKg * 35.0).round();
    final rounded = ((raw + 25) ~/ 50) * 50;
    return rounded.clamp(1500, 5000);
  }

  /// Resolves the effective daily water target in ml, accounting for custom
  /// override or weight-based recommendation plus optional active-day boost.
  int resolveEffectiveTargetMl({
    double? weightKg,
    bool hasActiveWorkoutOrActivity = false,
  }) {
    final base = isCustomTargetEnabled
        ? customTargetMl.clamp(500, 12000)
        : recommendedTargetMlForWeight(weightKg);
    if (activeDayBoostEnabled && hasActiveWorkoutOrActivity) {
      return (base + activeDayBoostMl).clamp(500, 12000);
    }
    return base;
  }

  /// Returns the current consecutive-day streak of meeting the water goal
  /// ending at [todayDateKey] (or yesterday if today is still in progress).
  int currentStreakDays(String todayDateKey) {
    if (completedDateKeys.isEmpty) return 0;
    final completedSet = completedDateKeys.toSet();
    final today = DateTime.tryParse(todayDateKey);
    if (today == null) return 0;

    String formatKey(DateTime d) {
      final y = d.year.toString().padLeft(4, '0');
      final m = d.month.toString().padLeft(2, '0');
      final day = d.day.toString().padLeft(2, '0');
      return '$y-$m-$day';
    }

    var cursor = completedSet.contains(todayDateKey)
        ? today
        : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (completedSet.contains(formatKey(cursor))) {
      streak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  List<HydrationLogEntry> logsForDate(String dateKey) =>
      dailyLogsByDate[dateKey] ?? const <HydrationLogEntry>[];

  HydrationSettingsState copyWith({
    bool? isCustomTargetEnabled,
    int? customTargetMl,
    bool? activeDayBoostEnabled,
    int? activeDayBoostMl,
    List<HydrationPreset>? presets,
    bool? remindersEnabled,
    int? reminderStartHour,
    int? reminderEndHour,
    int? reminderIntervalHours,
    bool? muteWhenGoalReached,
    List<String>? completedDateKeys,
    Map<String, List<HydrationLogEntry>>? dailyLogsByDate,
  }) {
    return HydrationSettingsState(
      isCustomTargetEnabled:
          isCustomTargetEnabled ?? this.isCustomTargetEnabled,
      customTargetMl: customTargetMl ?? this.customTargetMl,
      activeDayBoostEnabled:
          activeDayBoostEnabled ?? this.activeDayBoostEnabled,
      activeDayBoostMl: activeDayBoostMl ?? this.activeDayBoostMl,
      presets: presets ?? this.presets,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderStartHour: reminderStartHour ?? this.reminderStartHour,
      reminderEndHour: reminderEndHour ?? this.reminderEndHour,
      reminderIntervalHours:
          reminderIntervalHours ?? this.reminderIntervalHours,
      muteWhenGoalReached: muteWhenGoalReached ?? this.muteWhenGoalReached,
      completedDateKeys: completedDateKeys ?? this.completedDateKeys,
      dailyLogsByDate: dailyLogsByDate ?? this.dailyLogsByDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'isCustomTargetEnabled': isCustomTargetEnabled,
        'customTargetMl': customTargetMl,
        'activeDayBoostEnabled': activeDayBoostEnabled,
        'activeDayBoostMl': activeDayBoostMl,
        'presets': presets.map((e) => e.toJson()).toList(growable: false),
        'remindersEnabled': remindersEnabled,
        'reminderStartHour': reminderStartHour,
        'reminderEndHour': reminderEndHour,
        'reminderIntervalHours': reminderIntervalHours,
        'muteWhenGoalReached': muteWhenGoalReached,
        'completedDateKeys': completedDateKeys,
        'dailyLogsByDate': dailyLogsByDate.map(
          (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList(growable: false)),
        ),
      };

  factory HydrationSettingsState.fromJson(Map<String, dynamic> json) {
    final rawPresets = json['presets'];
    final parsedPresets = rawPresets is List && rawPresets.isNotEmpty
        ? rawPresets
            .whereType<Map<String, dynamic>>()
            .map(HydrationPreset.fromJson)
            .toList(growable: false)
        : defaultPresets;

    final rawCompleted = json['completedDateKeys'];
    final parsedCompleted = rawCompleted is List
        ? rawCompleted.whereType<String>().toList(growable: false)
        : const <String>[];

    final rawLogs = json['dailyLogsByDate'];
    final parsedLogs = <String, List<HydrationLogEntry>>{};
    if (rawLogs is Map<String, dynamic>) {
      for (final entry in rawLogs.entries) {
        if (entry.value is List) {
          parsedLogs[entry.key] = (entry.value as List)
              .whereType<Map<String, dynamic>>()
              .map(HydrationLogEntry.fromJson)
              .toList(growable: false);
        }
      }
    }

    return HydrationSettingsState(
      isCustomTargetEnabled: json['isCustomTargetEnabled'] as bool? ?? false,
      customTargetMl: (json['customTargetMl'] as num?)?.toInt() ?? 2500,
      activeDayBoostEnabled: json['activeDayBoostEnabled'] as bool? ?? true,
      activeDayBoostMl: (json['activeDayBoostMl'] as num?)?.toInt() ?? 500,
      presets: parsedPresets,
      remindersEnabled: json['remindersEnabled'] as bool? ?? false,
      reminderStartHour: (json['reminderStartHour'] as num?)?.toInt() ?? 9,
      reminderEndHour: (json['reminderEndHour'] as num?)?.toInt() ?? 22,
      reminderIntervalHours:
          (json['reminderIntervalHours'] as num?)?.toInt() ?? 2,
      muteWhenGoalReached: json['muteWhenGoalReached'] as bool? ?? true,
      completedDateKeys: parsedCompleted,
      dailyLogsByDate: parsedLogs,
    );
  }
}

class HydrationSettingsController
    extends StateNotifier<HydrationSettingsState> {
  HydrationSettingsController() : super(const HydrationSettingsState()) {
    _hydrate();
  }

  static const String _storageKey = 'calori_hydration_settings_v1';

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && mounted) {
        state = HydrationSettingsState.fromJson(decoded);
      }
    } catch (_) {
      // Keep safe defaults on storage read error.
    }
  }

  Future<void> _persist(HydrationSettingsState next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Best-effort local persistence.
    }
  }

  Future<void> setCustomTarget({
    required bool enabled,
    int? targetMl,
  }) async {
    final next = state.copyWith(
      isCustomTargetEnabled: enabled,
      customTargetMl:
          targetMl != null ? targetMl.clamp(500, 12000) : state.customTargetMl,
    );
    state = next;
    await _persist(next);
  }

  Future<void> setActiveDayBoost(bool enabled) async {
    final next = state.copyWith(activeDayBoostEnabled: enabled);
    state = next;
    await _persist(next);
  }

  Future<void> addCustomPreset({
    required String label,
    required int amountMl,
  }) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty || amountMl <= 0 || amountMl > 5000) return;
    final preset = HydrationPreset(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      labelTr: trimmed,
      labelEn: trimmed,
      amountMl: amountMl,
      iconName: amountMl >= 500 ? 'bottle' : 'glass',
    );
    final next = state.copyWith(presets: [...state.presets, preset]);
    state = next;
    await _persist(next);
  }

  Future<void> removePreset(String presetId) async {
    if (state.presets.length <= 1) return;
    final next = state.copyWith(
      presets: state.presets.where((p) => p.id != presetId).toList(growable: false),
    );
    state = next;
    await _persist(next);
  }

  Future<void> updateReminderSettings({
    bool? enabled,
    int? startHour,
    int? endHour,
    int? intervalHours,
    bool? muteWhenGoalReached,
  }) async {
    final nextStart = (startHour ?? state.reminderStartHour).clamp(5, 22);
    final nextEnd = (endHour ?? state.reminderEndHour).clamp(nextStart + 1, 23);
    final nextInterval = (intervalHours ?? state.reminderIntervalHours).clamp(1, 6);

    final next = state.copyWith(
      remindersEnabled: enabled ?? state.remindersEnabled,
      reminderStartHour: nextStart,
      reminderEndHour: nextEnd,
      reminderIntervalHours: nextInterval,
      muteWhenGoalReached: muteWhenGoalReached ?? state.muteWhenGoalReached,
    );
    state = next;
    await _persist(next);
  }

  Future<void> recordIntakeEvent({
    required String dateKey,
    required int amountMl,
    required int newTotalMl,
    required int effectiveTargetMl,
    String? label,
  }) async {
    final updatedLogs = Map<String, List<HydrationLogEntry>>.from(
      state.dailyLogsByDate,
    );
    final list = List<HydrationLogEntry>.from(updatedLogs[dateKey] ?? const []);
    if (amountMl > 0) {
      list.add(
        HydrationLogEntry(
          amountMl: amountMl,
          timestampIso: DateTime.now().toIso8601String(),
          label: label,
        ),
      );
    } else if (amountMl < 0 && list.isNotEmpty) {
      list.removeLast();
    }
    updatedLogs[dateKey] = list;

    // Keep at most 14 days of intraday logs to stay lightweight.
    if (updatedLogs.length > 14) {
      final sortedKeys = updatedLogs.keys.toList()..sort();
      for (final oldKey in sortedKeys.take(updatedLogs.length - 14)) {
        updatedLogs.remove(oldKey);
      }
    }

    final completed = Set<String>.from(state.completedDateKeys);
    if (newTotalMl >= effectiveTargetMl && effectiveTargetMl > 0) {
      completed.add(dateKey);
    } else {
      completed.remove(dateKey);
    }

    final next = state.copyWith(
      dailyLogsByDate: updatedLogs,
      completedDateKeys: completed.toList()..sort(),
    );
    state = next;
    await _persist(next);
  }

  Future<void> clearDateLogs(String dateKey) async {
    final updatedLogs = Map<String, List<HydrationLogEntry>>.from(
      state.dailyLogsByDate,
    )..remove(dateKey);
    final completed = Set<String>.from(state.completedDateKeys)..remove(dateKey);
    final next = state.copyWith(
      dailyLogsByDate: updatedLogs,
      completedDateKeys: completed.toList()..sort(),
    );
    state = next;
    await _persist(next);
  }
}

final hydrationSettingsProvider = StateNotifierProvider<
    HydrationSettingsController, HydrationSettingsState>(
  (ref) => HydrationSettingsController(),
);
