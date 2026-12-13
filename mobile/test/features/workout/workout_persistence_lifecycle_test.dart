import 'dart:convert';

import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/remote_workout_repository.dart';
import 'package:calori_mobile/features/workout/domain/workout_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _LifecycleAuthRepository implements AuthRepository {
  _LifecycleAuthRepository({this.user});

  AuthSessionUser? user;

  @override
  AuthSessionUser? get currentUser => user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => Stream.value(user);

  @override
  Future<String?> getAccessToken() async => user != null ? 'token_${user!.id}' : null;

  @override
  Future<AuthSessionUser?> restoreSession() async => user;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    user = AuthSessionUser(
      id: email.contains('user_a')
          ? 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
          : 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
      email: email,
      isDevelopmentMockUser: false,
    );
    return AuthResult.authenticated(user!);
  }

  @override
  Future<AuthResult> signUp({required String email, required String password, String? displayName}) async =>
      signIn(email: email, password: password);

  @override
  Future<void> signOut() async {
    user = null;
  }

  @override
  Future<AuthResult> resetPassword({required String email}) async =>
      AuthResult.passwordResetSent();
}

void main() {
  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: 'http://127.0.0.1:8000',
    receiveTimeout: Duration(seconds: 5),
  );

  const userAId = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const userBId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  const sampleExerciseId = '11111111-1111-1111-1111-111111111111';

  final backendDbSessions = <String, Map<String, dynamic>>{};
  final backendDbExercises = <String, Map<String, dynamic>>{};
  final backendDbSets = <String, Map<String, dynamic>>{};

  http.Response handleBackendRequest(http.Request request) {
    final authHeader = request.headers['authorization'] ?? '';
    final isUserA = authHeader.contains(userAId);
    final isUserB = authHeader.contains(userBId);
    final currentUserId = isUserA ? userAId : (isUserB ? userBId : null);

    if (currentUserId == null) {
      return http.Response(jsonEncode({'detail': 'Unauthorized'}), 401);
    }

    // 1. GET /exercises
    if (request.url.path == '/api/v1/workouts/exercises' && request.method == 'GET') {
      return http.Response(
        jsonEncode([
          {
            'id': sampleExerciseId,
            'name_en': 'Barbell Bench Press',
            'name_tr': 'Halter Bench Press',
            'primary_muscle_group': 'chest',
            'equipment': 'barbell',
            'category': 'compound_strength',
            'instructions_en': 'Press barbell.',
            'instructions_tr': 'Halteri itin.',
          }
        ]),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    // 2. GET /sessions
    if (request.url.path == '/api/v1/workouts/sessions' && request.method == 'GET') {
      final statusFilter = request.url.queryParameters['status'];
      final userSessions = backendDbSessions.values.where((s) {
        if (s['user_id'] != currentUserId) return false;
        if (statusFilter != null && s['status'] != statusFilter) return false;
        return true;
      }).toList();
      return http.Response(jsonEncode(userSessions), 200, headers: {'content-type': 'application/json'});
    }

    // 3. POST /sessions (start)
    if (request.url.path == '/api/v1/workouts/sessions' && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final sId = 'sess_${backendDbSessions.length + 1}';
      final session = {
        'id': sId,
        'user_id': currentUserId,
        'title': body['title'] ?? 'Workout',
        'status': 'in_progress',
        'started_at': body['started_at'] ?? '2026-04-06T10:00:00Z',
        'active_duration_seconds': 0,
        'notes': body['notes'],
        'exercises': <Map<String, dynamic>>[],
        'personal_records': <Map<String, dynamic>>[],
      };
      backendDbSessions[sId] = session;
      return http.Response(jsonEncode(session), 201, headers: {'content-type': 'application/json'});
    }

    // 4. GET /sessions/{id}
    if (request.url.path.startsWith('/api/v1/workouts/sessions/') && request.method == 'GET') {
      final sId = request.url.path.split('/').last;
      final session = backendDbSessions[sId];
      if (session == null || session['user_id'] != currentUserId) {
        return http.Response(jsonEncode({'detail': 'Session not found'}), 404);
      }
      return http.Response(jsonEncode(session), 200, headers: {'content-type': 'application/json'});
    }

    // 5. POST /sessions/{id}/exercises
    if (request.url.path.contains('/exercises') && request.method == 'POST') {
      final segments = request.url.path.split('/');
      final sId = segments[segments.length - 2];
      final session = backendDbSessions[sId];
      if (session == null || session['user_id'] != currentUserId) {
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final exId = 'sex_${backendDbExercises.length + 1}';
      final exObj = {
        'id': exId,
        'workout_session_id': sId,
        'user_id': currentUserId,
        'exercise_id': body['exercise_id'],
        'exercise_name_en_snapshot': 'Barbell Bench Press',
        'exercise_name_tr_snapshot': 'Halter Bench Press',
        'primary_muscle_group_snapshot': 'chest',
        'equipment_snapshot': 'barbell',
        'order_index': body['order_index'] ?? 0,
        'notes': body['notes'],
        'sets': <Map<String, dynamic>>[],
      };
      backendDbExercises[exId] = exObj;
      (session['exercises'] as List).add(exObj);
      return http.Response(jsonEncode(exObj), 201, headers: {'content-type': 'application/json'});
    }

    // 6. POST /session-exercises/{id}/sets
    if (request.url.path.contains('/sets') && request.method == 'POST') {
      final segments = request.url.path.split('/');
      final exId = segments[segments.length - 2];
      final exObj = backendDbExercises[exId];
      if (exObj == null || exObj['user_id'] != currentUserId) {
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final setId = 'set_${backendDbSets.length + 1}';
      final setObj = {
        'id': setId,
        'workout_session_exercise_id': exId,
        'user_id': currentUserId,
        'set_number': body['set_number'] ?? 1,
        'set_type': 'working',
        'weight_kg': body['weight_kg'] ?? 0.0,
        'reps': body['reps'] ?? 0,
        'rpe': body['rpe'],
        'is_completed': body['is_completed'] ?? false,
        'volume_kg': (body['weight_kg'] ?? 0.0) * (body['reps'] ?? 0),
      };
      backendDbSets[setId] = setObj;
      (exObj['sets'] as List).add(setObj);
      return http.Response(jsonEncode(setObj), 201, headers: {'content-type': 'application/json'});
    }

    // 7. POST /sessions/{id}/complete
    if (request.url.path.endsWith('/complete') && request.method == 'POST') {
      final segments = request.url.path.split('/');
      final sId = segments[segments.length - 2];
      final session = backendDbSessions[sId];
      if (session == null || session['user_id'] != currentUserId) {
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      session['status'] = 'completed';
      session['completed_at'] = '2026-04-06T11:00:00Z';
      session['active_duration_seconds'] = body['active_duration_seconds'] ?? 3600;
      session['notes'] = body['notes'] ?? session['notes'];
      return http.Response(jsonEncode(session), 200, headers: {'content-type': 'application/json'});
    }

    // 8. DELETE /sessions/{id}
    if (request.url.path.startsWith('/api/v1/workouts/sessions/') && request.method == 'DELETE') {
      final sId = request.url.path.split('/').last;
      final session = backendDbSessions[sId];
      if (session == null || session['user_id'] != currentUserId) {
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      }
      backendDbSessions.remove(sId);
      backendDbExercises.removeWhere((k, v) => v['workout_session_id'] == sId);
      return http.Response('', 204);
    }

    return http.Response(jsonEncode({'detail': 'Not found'}), 404);
  }

  group('Workout Persistence & Cross-User Security Lifecycle Tests', () {
    test('End-to-End Persistence: User A creates session, provider is disposed and recreated, User B is isolated', () async {
      final mockHttp = MockClient((req) async => handleBackendRequest(req));

      // -----------------------------------------------------------------------
      // Step 1: User A logs in and initializes Container 1
      // -----------------------------------------------------------------------
      final authRepoA = _LifecycleAuthRepository(
        user: const AuthSessionUser(
          id: userAId,
          email: 'user_a@calori.app',
          isDevelopmentMockUser: false,
        ),
      );

      var container1 = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(authRepoA),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: mockHttp,
              tokenProvider: () async => 'token_$userAId',
            ),
          ),
        ],
      );

      final repoA = container1.read(workoutRepositoryProvider);
      expect(repoA, isA<RemoteWorkoutRepository>());

      // Step 2 & 3: Create workout session, add exercise and sets
      final newSession = WorkoutSession(
        id: 'sess_client_1',
        dateKey: '2026-04-06',
        titleEn: 'Heavy Push Day',
        titleTr: 'Ağır İtiş Günü',
        startTime: DateTime.utc(2026, 4, 6, 10, 0),
        durationMinutes: 60,
        exercises: [
          WorkoutExercise(
            id: 'we_client_1',
            exercise: const Exercise(
              id: sampleExerciseId,
              nameEn: 'Barbell Bench Press',
              nameTr: 'Halter Bench Press',
              muscleGroups: [MuscleGroup.chest],
              equipment: ExerciseEquipment.barbell,
              category: ExerciseCategory.compound,
              instructionsEn: '',
              instructionsTr: '',
            ),
            sets: const [
              WorkoutSet(
                id: 'set_client_1',
                setNumber: 1,
                weightKg: 100.0,
                reps: 6,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'set_client_2',
                setNumber: 2,
                weightKg: 100.0,
                reps: 6,
                isCompleted: true,
              ),
            ],
          ),
        ],
        isCompleted: true,
      );

      final completedHistory = await repoA.completeAndRecordSession(newSession);
      expect(completedHistory.length, 1);
      final persistedSessionId = completedHistory.first.id;

      // Step 4: Confirm backend persisted the records in remote DB
      expect(backendDbSessions.containsKey(persistedSessionId), isTrue);
      expect(backendDbSessions[persistedSessionId]!['status'], 'completed');
      expect(backendDbSessions[persistedSessionId]!['user_id'], userAId);
      expect(backendDbExercises.length, 1);
      expect(backendDbSets.length, 2);

      // -----------------------------------------------------------------------
      // Step 5: DISPOSE Container 1 (Simulating app destruction / provider recreation)
      // -----------------------------------------------------------------------
      container1.dispose();

      // -----------------------------------------------------------------------
      // Step 6 & 7: Recreate fresh Container 2 for User A and confirm persistence
      // -----------------------------------------------------------------------
      final container2 = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(authRepoA),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: mockHttp,
              tokenProvider: () async => 'token_$userAId',
            ),
          ),
        ],
      );
      addTearDown(container2.dispose);

      final repoA2 = container2.read(workoutRepositoryProvider);
      final reloadedHistory = await repoA2.getCompletedSessions();

      expect(reloadedHistory.length, 1);
      expect(reloadedHistory.first.id, persistedSessionId);
      expect(reloadedHistory.first.titleEn, 'Heavy Push Day');
      expect(reloadedHistory.first.exercises.length, 1);
      expect(reloadedHistory.first.exercises.first.sets.length, 2);
      expect(reloadedHistory.first.exercises.first.sets.first.weightKg, 100.0);

      // -----------------------------------------------------------------------
      // Step 8 & 9: User A signs out, User B logs in
      // -----------------------------------------------------------------------
      final authRepoB = _LifecycleAuthRepository(
        user: const AuthSessionUser(
          id: userBId,
          email: 'user_b@calori.app',
          isDevelopmentMockUser: false,
        ),
      );

      final containerB = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(authRepoB),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: mockHttp,
              tokenProvider: () async => 'token_$userBId',
            ),
          ),
        ],
      );
      addTearDown(containerB.dispose);

      final repoB = containerB.read(workoutRepositoryProvider);

      // Step 10: Confirm User B cannot access User A's workout data
      final userBHistory = await repoB.getCompletedSessions();
      expect(userBHistory, isEmpty);

      final userBActive = await repoB.getActiveSession();
      expect(userBActive, isNull);

      // Step 11: User B attempts cross-user retrieval and deletion of User A's session -> 404
      final apiClientB = containerB.read(caloriApiClientProvider);
      expect(
        () => apiClientB.get('/api/v1/workouts/sessions/$persistedSessionId'),
        throwsA(isA<CaloriNotFoundException>()),
      );

      expect(
        () => apiClientB.delete('/api/v1/workouts/sessions/$persistedSessionId'),
        throwsA(isA<CaloriNotFoundException>()),
      );

      // Confirm User A's session remains untouched after User B's unauthorized delete attempt
      expect(backendDbSessions.containsKey(persistedSessionId), isTrue);
    });
  });
}
