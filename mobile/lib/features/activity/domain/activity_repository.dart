import 'dart:async';
import 'activity_models.dart';

/// Abstract repository contract for Daily Activity logging, retrieval, and management.
abstract class ActivityRepository {
  /// Retrieves activities optionally filtered by date, date range, or category.
  Future<List<DailyActivity>> getActivities({
    String? dateKey,
    String? startDateKey,
    String? endDateKey,
    ActivityCategory? category,
  });

  /// Retrieves a specific activity by its unique identifier.
  Future<DailyActivity> getActivity(String id);

  /// Creates and records a new physical activity entry.
  Future<DailyActivity> createActivity(DailyActivity activity);

  /// Updates an existing physical activity entry.
  Future<DailyActivity> updateActivity(DailyActivity activity);

  /// Deletes a physical activity entry by its ID.
  Future<void> deleteActivity(String id);

  /// Idempotently upserts a health-synced activity (Apple Health / Health Connect).
  Future<DailyActivity> syncActivity(DailyActivity activity);
}

/// In-memory mock repository used exclusively in debug builds with development mode active.
class LocalDevelopmentActivityRepository implements ActivityRepository {
  LocalDevelopmentActivityRepository({bool seedInitialData = true}) {
    if (seedInitialData) {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      _storage['mock-act-1'] = DailyActivity(
        id: 'mock-act-1',
        userId: 'dev-user',
        dateKey: today,
        category: ActivityCategory.walking,
        activityLabel: 'Morning Walk',
        durationMinutes: 30,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _storage['mock-act-2'] = DailyActivity(
        id: 'mock-act-2',
        userId: 'dev-user',
        dateKey: today,
        category: ActivityCategory.cardio,
        sportCode: 'running',
        activityLabel: 'Outdoor Run',
        durationMinutes: 25,
        grossEnergyKcal: 260.0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }
  }

  final Map<String, DailyActivity> _storage = {};
  int _counter = 0;

  @override
  Future<List<DailyActivity>> getActivities({
    String? dateKey,
    String? startDateKey,
    String? endDateKey,
    ActivityCategory? category,
  }) async {
    var items = _storage.values.toList();
    if (dateKey != null) {
      items = items.where((a) => a.dateKey == dateKey).toList();
    } else {
      if (startDateKey != null) {
        items = items.where((a) => a.dateKey.compareTo(startDateKey) >= 0).toList();
      }
      if (endDateKey != null) {
        items = items.where((a) => a.dateKey.compareTo(endDateKey) <= 0).toList();
      }
    }
    if (category != null) {
      items = items.where((a) => a.category == category).toList();
    }
    items.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return List.unmodifiable(items);
  }

  @override
  Future<DailyActivity> getActivity(String id) async {
    final activity = _storage[id];
    if (activity == null) {
      throw StateError('Activity $id not found.');
    }
    return activity;
  }

  @override
  Future<DailyActivity> createActivity(DailyActivity activity) async {
    final id = activity.id.isNotEmpty
        ? activity.id
        : 'mock-act-${DateTime.now().microsecondsSinceEpoch}-${++_counter}';
    final saved = activity.copyWith(
      id: id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _storage[id] = saved;
    return saved;
  }

  @override
  Future<DailyActivity> updateActivity(DailyActivity activity) async {
    if (!_storage.containsKey(activity.id)) {
      throw StateError('Cannot update activity ${activity.id}: not found.');
    }
    final updated = activity.copyWith(updatedAt: DateTime.now());
    _storage[activity.id] = updated;
    return updated;
  }

  @override
  Future<void> deleteActivity(String id) async {
    _storage.remove(id);
  }

  @override
  Future<DailyActivity> syncActivity(DailyActivity activity) async {
    DailyActivity? existing;
    if (activity.externalSyncId != null) {
      for (final item in _storage.values) {
        if (item.source == activity.source &&
            item.externalSyncId == activity.externalSyncId) {
          existing = item;
          break;
        }
      }
    }
    if (existing != null) {
      final updated = activity.copyWith(
        id: existing.id,
        userId: existing.userId,
        createdAt: existing.createdAt,
        updatedAt: DateTime.now(),
      );
      _storage[existing.id] = updated;
      return updated;
    }
    return createActivity(activity);
  }
}
