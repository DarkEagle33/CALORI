import 'dart:async';
import 'dart:convert';

import 'package:calori_mobile/core/config/app_config.dart';
import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/core/network/network_providers.dart';
import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/remote_workout_repository.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TestMockAuthRepository implements AuthRepository {
  _TestMockAuthRepository({this.user});

  AuthSessionUser? user;
  final _streamController = StreamController<AuthSessionUser?>.broadcast();

  @override
  AuthSessionUser? get currentUser => user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _streamController.stream;

  @override
  Future<String?> getAccessToken() async => user != null ? 'token_${user!.id}' : null;

  @override
  Future<AuthSessionUser?> restoreSession() async => user;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    user = AuthSessionUser(
      id: 'usr_${email.split('@').first}',
      email: email,
      isDevelopmentMockUser: false,
    );
    _streamController.add(user);
    return AuthResult.authenticated(user!);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    return signIn(email: email, password: password);
  }

  @override
  Future<void> signOut() async {
    user = null;
    _streamController.add(null);
  }

  @override
  Future<AuthResult> resetPassword({required String email}) async {
    return AuthResult.passwordResetSent();
  }
}

void main() {
  const testConfig = AppEnvironmentConfig(
    apiBaseUrl: 'http://127.0.0.1:8000',
    receiveTimeout: Duration(seconds: 5),
  );

  group('Workout Provider Dependency Injection & Safety Matrix Tests', () {
    test('localMock target produces LocalDevelopmentWorkoutRepository with sample data', () {
      final mockAuth = _TestMockAuthRepository(
        user: const AuthSessionUser(
          id: 'dev-user-1',
          email: 'dev@calori.local',
          isDevelopmentMockUser: true,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => true),
          authRepositoryProvider.overrideWithValue(mockAuth),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(workoutRepositoryProvider);
      expect(repo, isA<LocalDevelopmentWorkoutRepository>());

      final controller = container.read(workoutControllerProvider.notifier);
      expect(controller.state.filteredExercises.isNotEmpty, isTrue);
    });

    test('unauthenticatedBlock target throws CaloriUnauthenticatedRepositoryAccessException', () {
      final mockAuth = _TestMockAuthRepository(user: null);

      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(mockAuth),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(workoutRepositoryProvider),
        throwsA(isA<CaloriUnauthenticatedRepositoryAccessException>()),
      );
    });

    test('remoteApi target produces RemoteWorkoutRepository and triggers background refresh', () async {
      var exercisesFetched = false;
      var sessionsFetched = false;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/workouts/exercises') {
          exercisesFetched = true;
          return http.Response(
            jsonEncode([
              {
                'id': '11111111-1111-1111-1111-111111111111',
                'name_en': 'Overhead Press',
                'name_tr': 'Omuz Presi',
                'primary_muscle_group': 'shoulders',
                'equipment': 'barbell',
                'category': 'compound_strength',
                'instructions_en': 'Press overhead.',
                'instructions_tr': 'Yukarı itin.',
              }
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path == '/api/v1/workouts/sessions') {
          sessionsFetched = true;
          return http.Response(jsonEncode([]), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not found', 404);
      });

      final mockAuth = _TestMockAuthRepository(
        user: const AuthSessionUser(
          id: 'u1111111-1111-1111-1111-111111111111',
          email: 'user@calori.app',
          isDevelopmentMockUser: false,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(mockAuth),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: mockClient,
              tokenProvider: () async => 'remote_token_123',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(workoutRepositoryProvider);
      expect(repo, isA<RemoteWorkoutRepository>());
      expect(repo, isNot(isA<LocalDevelopmentWorkoutRepository>()));

      final state = container.read(workoutControllerProvider);
      expect(state, isNotNull);

      // Allow microtask to complete
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(exercisesFetched, isTrue);
      expect(sessionsFetched, isTrue);
      expect(container.read(workoutControllerProvider).filteredExercises.length, 1);
      expect(
        container.read(workoutControllerProvider).filteredExercises.first.nameEn,
        'Overhead Press',
      );
    });

    test('User switching / Sign-out wipes workout provider state and prevents cache leakage', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode([]), 200, headers: {'content-type': 'application/json'});
      });

      final mockAuth = _TestMockAuthRepository(
        user: const AuthSessionUser(
          id: 'user_a_id',
          email: 'user_a@calori.app',
          isDevelopmentMockUser: false,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          caloriDevelopmentModeProvider.overrideWith((ref) => false),
          authRepositoryProvider.overrideWithValue(mockAuth),
          caloriApiClientProvider.overrideWithValue(
            CaloriApiClient(
              config: testConfig,
              httpClient: mockClient,
              tokenProvider: () async => 'token_user_a',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Verify User A repository
      final repoA = container.read(workoutRepositoryProvider);
      expect(repoA, isA<RemoteWorkoutRepository>());

      // User signs out
      await container.read(authControllerProvider.notifier).signOut();

      // Once signed out in production, workoutRepositoryProvider throws unauthenticated error
      expect(
        () => container.read(workoutRepositoryProvider),
        throwsA(isA<CaloriUnauthenticatedRepositoryAccessException>()),
      );

      // User B signs in
      await container.read(authControllerProvider.notifier).signIn(
            email: 'user_b@calori.app',
            password: 'password123',
          );

      // User B gets a fresh repository instance
      final repoB = container.read(workoutRepositoryProvider);
      expect(repoB, isA<RemoteWorkoutRepository>());
      expect(identical(repoA, repoB), isFalse);
    });
  });
}
