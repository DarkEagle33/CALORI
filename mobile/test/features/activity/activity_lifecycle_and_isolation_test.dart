import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/activity/application/activity_controller.dart';
import 'package:calori_mobile/features/activity/domain/activity_models.dart';
import 'package:calori_mobile/features/activity/domain/remote_activity_repository.dart';

/// In-memory server simulation enforcing multi-tenant isolation at the transport level.
class IsolatedBackendServer {
  final Map<String, Map<String, dynamic>> _storage = {}; // id -> json

  http.StreamedResponse handleRequest(http.BaseRequest request) {
    final authHeader = request.headers['Authorization'] ?? '';
    final token = authHeader.replaceFirst('Bearer ', '').trim();
    final userId = token.contains('user_b') ? 'user-b-uuid' : 'user-a-uuid';

    final uri = request.url;
    final pathSegments = uri.pathSegments; // ['api', 'v1', 'activities', ...]

    // GET /api/v1/activities
    if (request.method == 'GET' && pathSegments.length == 3 && pathSegments[2] == 'activities') {
      final dateFilter = uri.queryParameters['date'];
      final userActivities = _storage.values.where((item) {
        if (item['user_id'] != userId) return false;
        if (dateFilter != null && item['log_date'] != dateFilter) return false;
        return true;
      }).toList();

      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(userActivities))),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    // POST /api/v1/activities
    if (request.method == 'POST' && pathSegments.length == 3 && pathSegments[2] == 'activities') {
      final req = request as http.Request;
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final id = 'act-${DateTime.now().microsecondsSinceEpoch}';
      final record = <String, dynamic>{
        'id': id,
        'user_id': userId,
        'log_date': body['log_date'],
        'activity_category': body['activity_category'],
        'sport_code': body['sport_code'],
        'activity_label': body['activity_label'],
        'duration_minutes': body['duration_minutes'],
        'gross_energy_kcal': body['gross_energy_kcal'],
        'source': body['source'] ?? 'manual',
        'dedup_status': 'primary',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };
      _storage[id] = record;
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(record))),
        201,
        headers: {'content-type': 'application/json'},
      );
    }

    // Single item operations: /api/v1/activities/{id}
    if (pathSegments.length == 4 && pathSegments[2] == 'activities') {
      final id = pathSegments[3];
      final record = _storage[id];

      // Tenant check: 404 if missing or belongs to another user
      if (record == null || record['user_id'] != userId) {
        return http.StreamedResponse(
          Stream.value(utf8.encode('{"detail": "Not found"}')),
          404,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.method == 'GET') {
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(record))),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.method == 'PATCH') {
        final req = request as http.Request;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body.containsKey('activity_label')) record['activity_label'] = body['activity_label'];
        if (body.containsKey('duration_minutes')) record['duration_minutes'] = body['duration_minutes'];
        if (body.containsKey('gross_energy_kcal')) record['gross_energy_kcal'] = body['gross_energy_kcal'];
        record['updated_at'] = DateTime.now().toIso8601String();

        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(record))),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.method == 'DELETE') {
        _storage.remove(id);
        return http.StreamedResponse(const Stream.empty(), 204);
      }
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode('{"detail": "Unhandled route"}')),
      404,
    );
  }
}

class TestClient extends http.BaseClient {
  TestClient(this.server);
  final IsolatedBackendServer server;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return server.handleRequest(request);
  }
}

void main() {
  group('Integrated Lifecycle & Multi-Tenant User Isolation Tests', () {
    late IsolatedBackendServer backendServer;
    const config = AppEnvironmentConfig(
      apiBaseUrl: 'http://127.0.0.1:8000',
      enableRequestLogging: false,
    );

    setUp(() {
      backendServer = IsolatedBackendServer();
    });

    ProviderContainer createContainerForUser(String userToken) {
      final testClient = TestClient(backendServer);
      final apiClient = CaloriApiClient(
        config: config,
        httpClient: testClient,
        tokenProvider: () async => userToken,
      );

      return ProviderContainer(
        overrides: [
          caloriApiClientProvider.overrideWithValue(apiClient),
          activityRepositoryProvider.overrideWithValue(
            RemoteDailyActivityRepository(apiClient),
          ),
        ],
      );
    }

    test('Complete Activity Lifecycle with User A, User B Isolation, and Container Recreation', () async {
      // Step 1: User A signs in
      final containerA = createContainerForUser('jwt_token_user_a');
      final controllerA = containerA.read(activityControllerProvider.notifier);
      await containerA.pump();

      // Step 2: User A creates an activity record
      final created = await controllerA.createActivity(
        category: ActivityCategory.walking,
        activityLabel: 'User A Morning Walk',
        durationMinutes: 35,
        dateKey: '2026-07-01',
      );
      expect(created.id, isNotEmpty);
      expect(created.activityLabel, 'User A Morning Walk');
      expect(containerA.read(activityControllerProvider).activities.length, 1);
      expect(containerA.read(activityControllerProvider).totalDurationMinutes, 35);

      // Step 3: User A retrieves the record
      final repoA = containerA.read(activityRepositoryProvider);
      final fetched = await repoA.getActivity(created.id);
      expect(fetched.id, created.id);
      expect(fetched.durationMinutes, 35);

      // Step 4: User A updates it
      final updated = await controllerA.updateActivity(
        fetched.copyWith(
          activityLabel: 'User A Extended Walk',
          durationMinutes: 50,
        ),
      );
      expect(updated.activityLabel, 'User A Extended Walk');
      expect(updated.durationMinutes, 50);
      expect(containerA.read(activityControllerProvider).totalDurationMinutes, 50);

      // Step 5: User B signs in -> Cannot access User A's records
      final containerB = createContainerForUser('jwt_token_user_b');
      final controllerB = containerB.read(activityControllerProvider.notifier);
      final repoB = containerB.read(activityRepositoryProvider);
      await containerB.pump();

      // User B listing activities sees 0 records
      await controllerB.loadActivitiesForDate('2026-07-01');
      expect(containerB.read(activityControllerProvider).activities, isEmpty);

      // User B trying to GET User A's activity receives 404
      expect(
        () => repoB.getActivity(created.id),
        throwsA(isA<CaloriApiException>()),
      );

      // User B trying to DELETE User A's activity receives 404
      expect(
        () => repoB.deleteActivity(created.id),
        throwsA(isA<CaloriApiException>()),
      );

      // User B creates their own activity
      final createdB = await controllerB.createActivity(
        category: ActivityCategory.cardio,
        sportCode: 'running',
        activityLabel: 'User B Evening Run',
        durationMinutes: 40,
        dateKey: '2026-07-01',
      );
      expect(containerB.read(activityControllerProvider).activities.length, 1);
      expect(containerB.read(activityControllerProvider).totalDurationMinutes, 40);

      // Step 6: User A deletes their activity
      await controllerA.deleteActivity(created.id);
      expect(containerA.read(activityControllerProvider).activities, isEmpty);
      expect(containerA.read(activityControllerProvider).totalDurationMinutes, 0);

      // Confirm User A's activity is truly gone
      expect(
        () => repoA.getActivity(created.id),
        throwsA(isA<CaloriApiException>()),
      );

      // User B's activity remains intact
      await controllerB.loadActivitiesForDate('2026-07-01');
      expect(containerB.read(activityControllerProvider).activities.length, 1);
      expect(containerB.read(activityControllerProvider).activities[0].id, createdB.id);

      // Step 7: Recreate the entire ProviderContainer for User B and verify persistence through remote API
      containerB.dispose();

      final freshContainerB = createContainerForUser('jwt_token_user_b');
      final freshControllerB = freshContainerB.read(activityControllerProvider.notifier);
      await freshControllerB.loadActivitiesForDate('2026-07-01');

      final freshStateB = freshContainerB.read(activityControllerProvider);
      expect(freshStateB.activities.length, 1);
      expect(freshStateB.activities[0].activityLabel, 'User B Evening Run');
      expect(freshStateB.totalDurationMinutes, 40);

      freshContainerB.dispose();
      containerA.dispose();
    });
  });
}
