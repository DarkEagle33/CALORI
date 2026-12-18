import 'dart:async';

import '../../../core/network/calori_api_client.dart';
import 'activity_models.dart';
import 'activity_repository.dart';

/// Production implementation of [ActivityRepository] interacting with the
/// CALORI FastAPI backend `/api/v1/activities` endpoints via [CaloriApiClient].
///
/// Features:
/// - Real-time network synchronization
/// - Authenticated Bearer token injection
/// - Type-safe error translation (CaloriApiException)
/// - Zero silent fallback to local mock repository in production
class RemoteDailyActivityRepository implements ActivityRepository {
  RemoteDailyActivityRepository(this._client);

  final CaloriApiClient _client;

  @override
  Future<List<DailyActivity>> getActivities({
    String? dateKey,
    String? startDateKey,
    String? endDateKey,
    ActivityCategory? category,
  }) async {
    final queryParams = <String, dynamic>{};
    if (dateKey != null) {
      queryParams['date'] = dateKey;
    } else {
      if (startDateKey != null) queryParams['start_date'] = startDateKey;
      if (endDateKey != null) queryParams['end_date'] = endDateKey;
    }
    if (category != null) {
      queryParams['category'] = category.storageKey;
    }

    final response = await _client.get(
      '/api/v1/activities',
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    if (response is List) {
      final list = <DailyActivity>[];
      for (final item in response) {
        if (item is Map<String, dynamic>) {
          list.add(DailyActivity.fromJson(item));
        }
      }
      return List.unmodifiable(list);
    }
    return const <DailyActivity>[];
  }

  @override
  Future<DailyActivity> getActivity(String id) async {
    final response = await _client.get('/api/v1/activities/$id');
    if (response is Map<String, dynamic>) {
      return DailyActivity.fromJson(response);
    }
    throw StateError('Invalid response format when retrieving activity $id');
  }

  @override
  Future<DailyActivity> createActivity(DailyActivity activity) async {
    final payload = activity.toCreatePayload();
    final response = await _client.post(
      '/api/v1/activities',
      body: payload,
    );

    if (response is Map<String, dynamic>) {
      return DailyActivity.fromJson(response);
    }
    throw StateError('Invalid response format when creating activity');
  }

  @override
  Future<DailyActivity> updateActivity(DailyActivity activity) async {
    final payload = activity.toUpdatePayload();
    final response = await _client.patch(
      '/api/v1/activities/${activity.id}',
      body: payload,
    );

    if (response is Map<String, dynamic>) {
      return DailyActivity.fromJson(response);
    }
    throw StateError('Invalid response format when updating activity ${activity.id}');
  }

  @override
  Future<void> deleteActivity(String id) async {
    await _client.delete('/api/v1/activities/$id');
  }

  @override
  Future<DailyActivity> syncActivity(DailyActivity activity) async {
    final payload = activity.toSyncPayload();
    final response = await _client.post(
      '/api/v1/activities/sync',
      body: payload,
    );

    if (response is Map<String, dynamic>) {
      return DailyActivity.fromJson(response);
    }
    throw StateError('Invalid response format when syncing activity');
  }
}
