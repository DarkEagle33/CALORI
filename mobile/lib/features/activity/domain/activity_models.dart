import 'package:flutter/material.dart';

/// Categories of physical activity distinguished in CALORI.
enum ActivityCategory {
  walking('walking'),
  cardio('cardio'),
  resistance('resistance'),
  sport('sport'),
  other('other');

  const ActivityCategory(this.storageKey);

  final String storageKey;

  static ActivityCategory fromStorageKey(String key) {
    for (final cat in ActivityCategory.values) {
      if (cat.storageKey == key) return cat;
    }
    return ActivityCategory.other;
  }

  IconData get icon {
    switch (this) {
      case ActivityCategory.walking:
        return Icons.directions_walk_rounded;
      case ActivityCategory.cardio:
        return Icons.directions_run_rounded;
      case ActivityCategory.resistance:
        return Icons.fitness_center_rounded;
      case ActivityCategory.sport:
        return Icons.sports_basketball_rounded;
      case ActivityCategory.other:
        return Icons.accessibility_new_rounded;
    }
  }

  String get defaultLabelEn {
    switch (this) {
      case ActivityCategory.walking:
        return 'Walking';
      case ActivityCategory.cardio:
        return 'Cardio';
      case ActivityCategory.resistance:
        return 'Resistance Training';
      case ActivityCategory.sport:
        return 'Sport';
      case ActivityCategory.other:
        return 'Lifestyle & Other';
    }
  }

  String get defaultLabelTr {
    switch (this) {
      case ActivityCategory.walking:
        return 'Yürüyüş';
      case ActivityCategory.cardio:
        return 'Kardiyo';
      case ActivityCategory.resistance:
        return 'Direnç Egzersizi';
      case ActivityCategory.sport:
        return 'Spor';
      case ActivityCategory.other:
        return 'Günlük Hareket & Diğer';
    }
  }
}

/// Domain entity representing a logged physical activity on a specific date.
@immutable
class DailyActivity {
  const DailyActivity({
    required this.id,
    required this.userId,
    required this.dateKey,
    required this.category,
    this.sportCode,
    required this.activityLabel,
    required this.durationMinutes,
    this.startedAt,
    this.endedAt,
    this.grossEnergyKcal,
    this.source = 'manual',
    this.externalSyncId,
    this.externalOrigin,
    this.workoutSessionId,
    this.dedupStatus = 'primary',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String dateKey; // 'YYYY-MM-DD'
  final ActivityCategory category;
  final String? sportCode;
  final String activityLabel;
  final int durationMinutes;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final double? grossEnergyKcal;
  final String source;
  final String? externalSyncId;
  final String? externalOrigin;
  final String? workoutSessionId;
  final String dedupStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  DailyActivity copyWith({
    String? id,
    String? userId,
    String? dateKey,
    ActivityCategory? category,
    String? sportCode,
    bool clearSportCode = false,
    String? activityLabel,
    int? durationMinutes,
    DateTime? startedAt,
    bool clearStartedAt = false,
    DateTime? endedAt,
    bool clearEndedAt = false,
    double? grossEnergyKcal,
    bool clearGrossEnergy = false,
    String? source,
    String? externalSyncId,
    String? externalOrigin,
    String? workoutSessionId,
    bool clearWorkoutSession = false,
    String? dedupStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DailyActivity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      dateKey: dateKey ?? this.dateKey,
      category: category ?? this.category,
      sportCode: clearSportCode ? null : (sportCode ?? this.sportCode),
      activityLabel: activityLabel ?? this.activityLabel,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      grossEnergyKcal: clearGrossEnergy ? null : (grossEnergyKcal ?? this.grossEnergyKcal),
      source: source ?? this.source,
      externalSyncId: externalSyncId ?? this.externalSyncId,
      externalOrigin: externalOrigin ?? this.externalOrigin,
      workoutSessionId: clearWorkoutSession ? null : (workoutSessionId ?? this.workoutSessionId),
      dedupStatus: dedupStatus ?? this.dedupStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? fallback;
    return fallback;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  factory DailyActivity.fromJson(Map<String, dynamic> json) {
    return DailyActivity(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      dateKey: json['log_date']?.toString() ?? '',
      category: ActivityCategory.fromStorageKey(json['activity_category']?.toString() ?? 'other'),
      sportCode: json['sport_code']?.toString(),
      activityLabel: json['activity_label']?.toString() ?? '',
      durationMinutes: _parseInt(json['duration_minutes']),
      startedAt: json['started_at'] != null ? DateTime.tryParse(json['started_at'].toString()) : null,
      endedAt: json['ended_at'] != null ? DateTime.tryParse(json['ended_at'].toString()) : null,
      grossEnergyKcal: _parseDouble(json['gross_energy_kcal']),
      source: json['source']?.toString() ?? 'manual',
      externalSyncId: json['external_sync_id']?.toString(),
      externalOrigin: json['external_origin']?.toString(),
      workoutSessionId: json['workout_session_id']?.toString(),
      dedupStatus: json['dedup_status']?.toString() ?? 'primary',
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'log_date': dateKey,
      'activity_category': category.storageKey,
      if (sportCode != null) 'sport_code': sportCode,
      'activity_label': activityLabel,
      'duration_minutes': durationMinutes,
      if (startedAt != null) 'started_at': startedAt!.toIso8601String(),
      if (endedAt != null) 'ended_at': endedAt!.toIso8601String(),
      if (grossEnergyKcal != null) 'gross_energy_kcal': grossEnergyKcal,
      'source': source,
      if (externalSyncId != null) 'external_sync_id': externalSyncId,
      if (externalOrigin != null) 'external_origin': externalOrigin,
      if (workoutSessionId != null) 'workout_session_id': workoutSessionId,
      'dedup_status': dedupStatus,
    };
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'log_date': dateKey,
      'activity_category': category.storageKey,
      if (sportCode != null) 'sport_code': sportCode,
      'activity_label': activityLabel,
      'duration_minutes': durationMinutes,
      if (startedAt != null) 'started_at': startedAt!.toIso8601String(),
      if (endedAt != null) 'ended_at': endedAt!.toIso8601String(),
      if (grossEnergyKcal != null) 'gross_energy_kcal': grossEnergyKcal,
      'source': source,
      if (externalSyncId != null) 'external_sync_id': externalSyncId,
      if (externalOrigin != null) 'external_origin': externalOrigin,
    };
  }

  Map<String, dynamic> toCreatePayload() {
    return {
      'log_date': dateKey,
      'activity_category': category.storageKey,
      if (sportCode != null) 'sport_code': sportCode,
      'activity_label': activityLabel,
      'duration_minutes': durationMinutes,
      if (startedAt != null) 'started_at': startedAt!.toIso8601String(),
      if (endedAt != null) 'ended_at': endedAt!.toIso8601String(),
      if (grossEnergyKcal != null) 'gross_energy_kcal': grossEnergyKcal,
      'source': source,
      if (workoutSessionId != null) 'workout_session_id': workoutSessionId,
    };
  }

  Map<String, dynamic> toUpdatePayload() {
    return {
      'log_date': dateKey,
      'activity_category': category.storageKey,
      if (sportCode != null) 'sport_code': sportCode,
      'activity_label': activityLabel,
      'duration_minutes': durationMinutes,
      if (startedAt != null) 'started_at': startedAt!.toIso8601String(),
      if (endedAt != null) 'ended_at': endedAt!.toIso8601String(),
      if (grossEnergyKcal != null) 'gross_energy_kcal': grossEnergyKcal,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyActivity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          dateKey == other.dateKey &&
          category == other.category &&
          sportCode == other.sportCode &&
          activityLabel == other.activityLabel &&
          durationMinutes == other.durationMinutes &&
          grossEnergyKcal == other.grossEnergyKcal &&
          source == other.source &&
          workoutSessionId == other.workoutSessionId &&
          dedupStatus == other.dedupStatus;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      dateKey.hashCode ^
      category.hashCode ^
      sportCode.hashCode ^
      activityLabel.hashCode ^
      durationMinutes.hashCode ^
      grossEnergyKcal.hashCode ^
      source.hashCode ^
      workoutSessionId.hashCode ^
      dedupStatus.hashCode;
}
