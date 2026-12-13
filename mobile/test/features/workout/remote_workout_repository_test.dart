import 'dart:convert';
import 'dart:io';

import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/features/workout/domain/remote_workout_repository.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const testBaseUrl = 'http://127.0.0.1:8000';
  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: testBaseUrl,
    receiveTimeout: Duration(seconds: 5),
  );

  const sampleExerciseId1 = '11111111-1111-1111-1111-111111111111';
  const sampleExerciseId2 = '22222222-2222-2222-2222-222222222222';
  const sampleSessionId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const sampleSessionExId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  const sampleSetId = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

  final sampleExercisesJson = [
    {
      'id': sampleExerciseId1,
      'code': 'BARBELL_BENCH_PRESS',
      'name_en': 'Barbell Bench Press',
      'name_tr': 'Halter Bench Press',
      'primary_muscle_group': 'chest',
      'secondary_muscle_groups': ['triceps', 'shoulders'],
      'equipment': 'barbell',
      'category': 'compound_strength',
      'instructions_en': 'Lower bar to chest and press up.',
      'instructions_tr': 'Barı göğse indirin ve yukarı itin.',
      'is_mock_catalog_item': false,
    },
    {
      'id': sampleExerciseId2,
      'code': 'BARBELL_SQUAT',
      'name_en': 'Barbell Back Squat',
      'name_tr': 'Halter Squat',
      'primary_muscle_group': 'legs',
      'equipment': 'barbell',
      'category': 'compound_strength',
      'instructions_en': 'Descend below parallel and stand up.',
      'instructions_tr': 'Paralel altına inin ve kalkın.',
      'is_mock_catalog_item': false,
    },
  ];

  final sampleSessionDetailJson = {
    'id': sampleSessionId,
    'user_id': '99999999-9999-9999-9999-999999999999',
    'title': 'Upper Body Push',
    'status': 'in_progress',
    'started_at': '2026-04-06T10:00:00Z',
    'active_duration_seconds': 1800,
    'notes': 'Great session',
    'completed_exercise_count': 1,
    'completed_set_count': 2,
    'total_volume_kg': 1600.0,
    'exercises': [
      {
        'id': sampleSessionExId,
        'workout_session_id': sampleSessionId,
        'user_id': '99999999-9999-9999-9999-999999999999',
        'exercise_id': sampleExerciseId1,
        'exercise_name_en_snapshot': 'Barbell Bench Press',
        'exercise_name_tr_snapshot': 'Halter Bench Press',
        'primary_muscle_group_snapshot': 'chest',
        'equipment_snapshot': 'barbell',
        'order_index': 0,
        'rest_timer_seconds': 90,
        'sets': [
          {
            'id': sampleSetId,
            'workout_session_exercise_id': sampleSessionExId,
            'user_id': '99999999-9999-9999-9999-999999999999',
            'set_number': 1,
            'set_type': 'working',
            'weight_kg': 100.0,
            'reps': 8,
            'rpe': 8.5,
            'is_completed': true,
            'volume_kg': 800.0,
          },
          {
            'id': 'dddddddd-dddd-dddd-dddd-dddddddddddd',
            'workout_session_exercise_id': sampleSessionExId,
            'user_id': '99999999-9999-9999-9999-999999999999',
            'set_number': 2,
            'set_type': 'working',
            'weight_kg': 100.0,
            'reps': 8,
            'rpe': 9.0,
            'is_completed': true,
            'volume_kg': 800.0,
          },
        ],
      },
    ],
    'personal_records': [],
  };

  group('RemoteWorkoutRepository Unit Tests', () {
    test('getAllExercises parses catalog and populates cache', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/workouts/exercises');
        expect(request.url.queryParameters['limit'], '100');
        return http.Response(jsonEncode(sampleExercisesJson), 200, headers: {
          'content-type': 'application/json',
        });
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final exercises = await repo.getAllExercises();
      expect(exercises.length, 2);
      expect(exercises[0].nameEn, 'Barbell Bench Press');
      expect(exercises[0].muscleGroups, [MuscleGroup.chest]);
      expect(exercises[1].nameEn, 'Barbell Back Squat');
      expect(exercises[1].muscleGroups, [MuscleGroup.legs]);
    });

    test('searchAndFilterExercises forwards query parameters correctly', () async {
      String? capturedQuery;
      String? capturedMuscle;
      String? capturedEquipment;

      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v1/workouts/exercises');
        capturedQuery = request.url.queryParameters['query'];
        capturedMuscle = request.url.queryParameters['muscle_group'];
        capturedEquipment = request.url.queryParameters['equipment'];
        return http.Response(jsonEncode([sampleExercisesJson[0]]), 200, headers: {
          'content-type': 'application/json',
        });
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final result = await repo.searchAndFilterExercises(
        query: 'bench',
        muscleGroup: MuscleGroup.chest,
        equipment: ExerciseEquipment.barbell,
      );

      expect(capturedQuery, 'bench');
      expect(capturedMuscle, 'chest');
      expect(capturedEquipment, 'barbell');
      expect(result.length, 1);
      expect(result.first.nameEn, 'Barbell Bench Press');
    });

    test('getActiveSession returns null when no in-progress session exists', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions') {
          expect(request.url.queryParameters['status'], 'in_progress');
          return http.Response(jsonEncode([]), 200, headers: {
            'content-type': 'application/json',
          });
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final active = await repo.getActiveSession();
      expect(active, isNull);
    });

    test('getActiveSession returns populated WorkoutSession when in-progress session exists', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions') {
          return http.Response(
            jsonEncode([
              {'id': sampleSessionId, 'title': 'Upper Body Push', 'status': 'in_progress'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/$sampleSessionId') {
          return http.Response(
            jsonEncode(sampleSessionDetailJson),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final active = await repo.getActiveSession();
      expect(active, isNotNull);
      expect(active!.id, sampleSessionId);
      expect(active.titleEn, 'Upper Body Push');
      expect(active.exercises.length, 1);
      expect(active.exercises.first.sets.length, 2);
      expect(active.exercises.first.sets.first.weightKg, 100.0);
    });

    test('getCompletedSessions fetches list and full details sorted newest-first', () async {
      final completedListJson = [
        {
          'id': 'sess_old',
          'title': 'Leg Day',
          'status': 'completed',
          'started_at': '2026-04-01T10:00:00Z',
          'active_duration_seconds': 3600,
        },
        {
          'id': 'sess_new',
          'title': 'Chest Day',
          'status': 'completed',
          'started_at': '2026-04-05T10:00:00Z',
          'active_duration_seconds': 3600,
        },
      ];

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions') {
          expect(request.url.queryParameters['status'], 'completed');
          return http.Response(jsonEncode(completedListJson), 200, headers: {
            'content-type': 'application/json',
          });
        } else if (request.url.path == '/api/v1/workouts/sessions/sess_old') {
          return http.Response(
            jsonEncode({
              'id': 'sess_old',
              'user_id': '99999999-9999-9999-9999-999999999999',
              'title': 'Leg Day',
              'status': 'completed',
              'started_at': '2026-04-01T10:00:00Z',
              'active_duration_seconds': 3600,
              'exercises': [],
              'personal_records': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/sess_new') {
          return http.Response(
            jsonEncode({
              'id': 'sess_new',
              'user_id': '99999999-9999-9999-9999-999999999999',
              'title': 'Chest Day',
              'status': 'completed',
              'started_at': '2026-04-05T10:00:00Z',
              'active_duration_seconds': 3600,
              'exercises': [],
              'personal_records': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final sessions = await repo.getCompletedSessions();
      expect(sessions.length, 2);
      // Newest first
      expect(sessions[0].titleEn, 'Chest Day');
      expect(sessions[1].titleEn, 'Leg Day');
    });

    test('saveActiveSession(null) discards in-progress session', () async {
      var discardCalled = false;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions' && request.method == 'GET') {
          return http.Response(
            jsonEncode([{'id': sampleSessionId}]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/$sampleSessionId/discard' &&
            request.method == 'POST') {
          discardCalled = true;
          return http.Response(
            jsonEncode({'id': sampleSessionId, 'status': 'cancelled'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      await repo.saveActiveSession(null);
      expect(discardCalled, isTrue);
    });

    test('completeAndRecordSession finalizes session and returns updated history', () async {
      var completeCalled = false;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions' &&
            request.method == 'GET' &&
            request.url.queryParameters['status'] == 'in_progress') {
          return http.Response(
            jsonEncode([{'id': sampleSessionId}]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/$sampleSessionId' &&
            request.method == 'PATCH') {
          return http.Response(
            jsonEncode({'id': sampleSessionId, 'status': 'in_progress'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/$sampleSessionId/complete' &&
            request.method == 'POST') {
          completeCalled = true;
          return http.Response(
            jsonEncode({'id': sampleSessionId, 'status': 'completed'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions' &&
            request.method == 'GET' &&
            request.url.queryParameters['status'] == 'completed') {
          return http.Response(
            jsonEncode([
              {
                'id': sampleSessionId,
                'title': 'Completed Push',
                'status': 'completed',
                'started_at': '2026-04-06T10:00:00Z',
                'active_duration_seconds': 3600,
              }
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions/$sampleSessionId' &&
            request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'id': sampleSessionId,
              'user_id': '99999999-9999-9999-9999-999999999999',
              'title': 'Completed Push',
              'status': 'completed',
              'started_at': '2026-04-06T10:00:00Z',
              'active_duration_seconds': 3600,
              'exercises': [],
              'personal_records': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final sessionToComplete = WorkoutSession(
        id: sampleSessionId,
        dateKey: '2026-04-06',
        titleEn: 'Completed Push',
        titleTr: 'Tamamlanan Push',
        startTime: DateTime.utc(2026, 4, 6, 10, 0),
        durationMinutes: 60,
        exercises: const [],
        isCompleted: true,
      );

      final history = await repo.completeAndRecordSession(sessionToComplete);
      expect(completeCalled, isTrue);
      expect(history.length, 1);
      expect(history.first.id, sampleSessionId);
      expect(history.first.isCompleted, isTrue);
    });

    test('clearHistory issues DELETE requests for all completed sessions', () async {
      final deletedIds = <String>[];

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/sessions' && request.method == 'GET') {
          return http.Response(
            jsonEncode([
              {'id': 'sess_1'},
              {'id': 'sess_2'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.method == 'DELETE' && request.url.path.startsWith('/api/v1/workouts/sessions/')) {
          final id = request.url.path.split('/').last;
          deletedIds.add(id);
          return http.Response('', 204);
        }
        return http.Response('Not found', 404);
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      final result = await repo.clearHistory();
      expect(result, isEmpty);
      expect(deletedIds, ['sess_1', 'sess_2']);
    });

    test('Authentication failure (401) is translated to CaloriUnauthorizedException without fallback', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'detail': 'Token expired or invalid'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'expired_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      expect(
        () => repo.getAllExercises(),
        throwsA(isA<CaloriUnauthorizedException>()),
      );

      expect(
        () => repo.getCompletedSessions(),
        throwsA(isA<CaloriUnauthorizedException>()),
      );
    });

    test('Network failure propagates CaloriNetworkException without silent fallback', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Connection refused');
      });

      final apiClient = CaloriApiClient(
        config: testConfig,
        httpClient: mockClient,
        tokenProvider: () async => 'jwt_token',
      );
      final repo = RemoteWorkoutRepository(apiClient);

      expect(
        () => repo.getAllExercises(),
        throwsA(isA<CaloriNetworkException>()),
      );
    });
  });
}
