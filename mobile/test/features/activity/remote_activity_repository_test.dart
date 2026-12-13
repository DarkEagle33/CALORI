import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/features/activity/domain/activity_models.dart';
import 'package:calori_mobile/features/activity/domain/remote_activity_repository.dart';

class MockHttpClient extends http.BaseClient {
  MockHttpClient(this._handler);

  final FutureOr<http.StreamedResponse> Function(http.BaseRequest request) _handler;
  final List<http.BaseRequest> recordedRequests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    recordedRequests.add(request);
    return _handler(request);
  }
}

void main() {
  group('RemoteDailyActivityRepository Unit Tests', () {
    const config = AppEnvironmentConfig(
      apiBaseUrl: 'http://127.0.0.1:8000',
      enableRequestLogging: false,
    );

    test('getActivities calls GET /api/v1/activities with query parameters', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        const jsonBody = '''
        [
          {
            "id": "act-1",
            "user_id": "u1",
            "log_date": "2026-06-01",
            "activity_category": "walking",
            "activity_label": "Brisk Walk",
            "duration_minutes": 30,
            "source": "manual",
            "dedup_status": "primary",
            "created_at": "2026-06-01T08:00:00Z",
            "updated_at": "2026-06-01T08:00:00Z"
          }
        ]
        ''';
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonBody)),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_test_token',
      );
      final repo = RemoteDailyActivityRepository(apiClient);

      final list = await repo.getActivities(
        dateKey: '2026-06-01',
        category: ActivityCategory.walking,
      );

      expect(list.length, 1);
      expect(list[0].id, 'act-1');
      expect(list[0].category, ActivityCategory.walking);
      expect(list[0].durationMinutes, 30);

      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.url.path, '/api/v1/activities');
      expect(capturedRequest!.url.queryParameters['date'], '2026-06-01');
      expect(capturedRequest!.url.queryParameters['category'], 'walking');
      expect(capturedRequest!.headers['Authorization'], 'Bearer jwt_test_token');
    });

    test('createActivity sends POST /api/v1/activities and deserializes response', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        const responseJson = '''
        {
          "id": "new-act-uuid",
          "user_id": "u1",
          "log_date": "2026-06-02",
          "activity_category": "cardio",
          "sport_code": "running",
          "activity_label": "Morning Run",
          "duration_minutes": 40,
          "gross_energy_kcal": 350.0,
          "source": "manual",
          "dedup_status": "primary",
          "created_at": "2026-06-02T07:00:00Z",
          "updated_at": "2026-06-02T07:00:00Z"
        }
        ''';
        return http.StreamedResponse(
          Stream.value(utf8.encode(responseJson)),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_test_token',
      );
      final repo = RemoteDailyActivityRepository(apiClient);

      final created = await repo.createActivity(
        const DailyActivity(
          id: '',
          userId: '',
          dateKey: '2026-06-02',
          category: ActivityCategory.cardio,
          sportCode: 'running',
          activityLabel: 'Morning Run',
          durationMinutes: 40,
          grossEnergyKcal: 350.0,
        ),
      );

      expect(created.id, 'new-act-uuid');
      expect(created.category, ActivityCategory.cardio);
      expect(created.sportCode, 'running');
      expect(created.durationMinutes, 40);
      expect(capturedRequest?.method, 'POST');
      expect(capturedRequest?.url.path, '/api/v1/activities');
    });

    test('updateActivity sends PATCH /api/v1/activities/{id}', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        const responseJson = '''
        {
          "id": "act-to-update",
          "user_id": "u1",
          "log_date": "2026-06-03",
          "activity_category": "walking",
          "activity_label": "Updated Long Walk",
          "duration_minutes": 60,
          "source": "manual",
          "dedup_status": "primary",
          "created_at": "2026-06-03T07:00:00Z",
          "updated_at": "2026-06-03T07:30:00Z"
        }
        ''';
        return http.StreamedResponse(
          Stream.value(utf8.encode(responseJson)),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_test_token',
      );
      final repo = RemoteDailyActivityRepository(apiClient);

      final updated = await repo.updateActivity(
        const DailyActivity(
          id: 'act-to-update',
          userId: 'u1',
          dateKey: '2026-06-03',
          category: ActivityCategory.walking,
          activityLabel: 'Updated Long Walk',
          durationMinutes: 60,
        ),
      );

      expect(updated.id, 'act-to-update');
      expect(updated.activityLabel, 'Updated Long Walk');
      expect(updated.durationMinutes, 60);
      expect(capturedRequest?.method, 'PATCH');
      expect(capturedRequest?.url.path, '/api/v1/activities/act-to-update');
    });

    test('deleteActivity sends DELETE /api/v1/activities/{id}', () async {
      http.BaseRequest? capturedRequest;
      final mockClient = MockHttpClient((req) async {
        capturedRequest = req;
        return http.StreamedResponse(const Stream.empty(), 204);
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_test_token',
      );
      final repo = RemoteDailyActivityRepository(apiClient);

      await repo.deleteActivity('act-to-delete');

      expect(capturedRequest?.method, 'DELETE');
      expect(capturedRequest?.url.path, '/api/v1/activities/act-to-delete');
    });

    test('RemoteDailyActivityRepository propagates CaloriNetworkException on network failure', () async {
      final mockClient = MockHttpClient((req) async {
        throw http.ClientException('Network connection refused');
      });

      final apiClient = CaloriApiClient(
        config: config,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_test_token',
      );
      final repo = RemoteDailyActivityRepository(apiClient);

      expect(
        () => repo.getActivities(),
        throwsA(isA<CaloriNetworkException>()),
      );
    });
  });
}
