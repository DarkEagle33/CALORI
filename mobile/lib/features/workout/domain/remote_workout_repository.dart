import 'dart:async';

import '../../../core/network/api_exceptions.dart';
import '../../../core/network/calori_api_client.dart';
import '../../../core/network/dto/workout_dto.dart';
import 'workout_models.dart';
import 'workout_repository.dart';

/// Production implementation of [WorkoutRepository] communicating with the
/// CALORI FastAPI backend via [CaloriApiClient].
///
/// Features supported:
/// - Exercise catalog browsing & filtering (`GET /api/v1/workouts/exercises`)
/// - Workout history retrieval (`GET /api/v1/workouts/sessions?status=completed`)
/// - Workout session details (`GET /api/v1/workouts/sessions/{id}`)
/// - Active session tracking & creation (`POST /api/v1/workouts/sessions`)
/// - Real-time active session mutations (`PATCH /api/v1/workouts/sessions/{id}`)
/// - Exercise blocks in session (`POST /api/v1/workouts/sessions/{id}/exercises`, `DELETE /session-exercises/{id}`)
/// - Sets in session (`POST /session-exercises/{id}/sets`, `PATCH /sets/{id}`, `DELETE /sets/{id}`)
/// - Workout session completion (`POST /api/v1/workouts/sessions/{id}/complete`)
/// - Workout session discarding (`POST /api/v1/workouts/sessions/{id}/discard`)
/// - Workout session deletion (`DELETE /api/v1/workouts/sessions/{id}`)
/// - All-time personal records (`GET /api/v1/workouts/personal-records`)
///
/// Security & Multi-Tenancy:
/// - All requests authenticate via [CaloriApiClient] bearer tokens.
/// - Database-level RLS and user ownership enforcement guarantee tenant isolation.
/// - Never falls back silently to local in-memory storage on failure.
/// - Instance-scoped caching prevents data leakage across user sessions.
class RemoteWorkoutRepository implements WorkoutRepository {
  RemoteWorkoutRepository(this._client);

  final CaloriApiClient _client;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// In-memory catalog cache to enrich session exercises.
  final Map<String, Exercise> _cachedExercises = {};

  /// Tracking active session state on backend.
  String? _activeSessionId;
  final Map<String, String> _remoteExerciseIds = {}; // localWorkoutExerciseId -> remoteSessionExerciseId
  final Map<String, String> _remoteSetIds = {}; // localSetId -> remoteSetId

  /// Helper to test if a string is a valid UUID.
  static bool isUuid(String value) => _uuidRegex.hasMatch(value);

  @override
  Future<List<Exercise>> getAllExercises() async {
    final response = await _client.get(
      '/api/v1/workouts/exercises',
      queryParameters: {'limit': 100},
    );

    if (response is List) {
      final list = <Exercise>[];
      for (final item in response) {
        if (item is Map<String, dynamic>) {
          final dto = ExerciseDto.fromJson(item);
          final domain = dto.toDomain();
          _cachedExercises[domain.id] = domain;
          list.add(domain);
        }
      }
      return List.unmodifiable(list);
    }

    return const <Exercise>[];
  }

  @override
  Future<List<Exercise>> searchAndFilterExercises({
    String query = '',
    MuscleGroup? muscleGroup,
    ExerciseEquipment? equipment,
  }) async {
    final trimmed = query.trim();
    final queryParams = <String, dynamic>{'limit': 100};

    if (trimmed.isNotEmpty) {
      queryParams['query'] = trimmed;
    }
    if (muscleGroup != null) {
      queryParams['muscle_group'] = muscleGroup.name;
    }
    if (equipment != null) {
      queryParams['equipment'] = equipment.name;
    }

    final response = await _client.get(
      '/api/v1/workouts/exercises',
      queryParameters: queryParams,
    );

    if (response is List) {
      final list = <Exercise>[];
      for (final item in response) {
        if (item is Map<String, dynamic>) {
          final dto = ExerciseDto.fromJson(item);
          final domain = dto.toDomain();
          _cachedExercises[domain.id] = domain;
          list.add(domain);
        }
      }
      return List.unmodifiable(list);
    }

    return const <Exercise>[];
  }

  @override
  Future<List<WorkoutSession>> getCompletedSessions() async {
    final response = await _client.get(
      '/api/v1/workouts/sessions',
      queryParameters: {'status': 'completed', 'limit': 50},
    );

    if (response is! List || response.isEmpty) {
      return const <WorkoutSession>[];
    }

    final sessionFutures = response.map((item) async {
      if (item is! Map<String, dynamic>) return null;
      final sessionId = item['id'] as String?;
      if (sessionId == null) return null;

      try {
        final detail = await _client.get('/api/v1/workouts/sessions/$sessionId');
        if (detail is Map<String, dynamic>) {
          final dto = WorkoutSessionDto.fromJson(detail);
          return dto.toDomain(_cachedExercises);
        }
      } catch (_) {
        // Fallback to basic list item conversion if single detail lookup fails
        final dto = WorkoutSessionDto.fromJson(item);
        return dto.toDomain(_cachedExercises);
      }
      return null;
    });

    final results = await Future.wait(sessionFutures);
    final sessions = results.whereType<WorkoutSession>().toList();
    sessions.sort((a, b) => b.startTime.compareTo(a.startTime));
    return List.unmodifiable(sessions);
  }

  @override
  Future<WorkoutSession?> getActiveSession() async {
    final response = await _client.get(
      '/api/v1/workouts/sessions',
      queryParameters: {'status': 'in_progress', 'limit': 1},
    );

    if (response is! List || response.isEmpty) {
      _activeSessionId = null;
      _remoteExerciseIds.clear();
      _remoteSetIds.clear();
      return null;
    }

    final first = response.first;
    if (first is! Map<String, dynamic>) return null;
    final sessionId = first['id'] as String?;
    if (sessionId == null) return null;

    final detail = await _client.get('/api/v1/workouts/sessions/$sessionId');
    if (detail is! Map<String, dynamic>) return null;

    final dto = WorkoutSessionDto.fromJson(detail);
    _activeSessionId = dto.id;

    // Track remote IDs for fast delta updates
    _remoteExerciseIds.clear();
    _remoteSetIds.clear();
    for (final ex in dto.exercises) {
      _remoteExerciseIds[ex.id] = ex.id;
      for (final s in ex.sets) {
        _remoteSetIds[s.id] = s.id;
      }
    }

    return dto.toDomain(_cachedExercises);
  }

  /// Ensures an exercise has a valid backend UUID, creating a custom exercise if necessary.
  Future<String> _ensureValidExerciseUuid(Exercise exercise) async {
    if (isUuid(exercise.id)) {
      return exercise.id;
    }

    // Dev catalog or non-UUID custom item: create custom exercise on backend to acquire valid UUID
    final payload = {
      'name_en': exercise.nameEn,
      'name_tr': exercise.nameTr,
      'primary_muscle_group': exercise.muscleGroups.isNotEmpty
          ? exercise.muscleGroups.first.name
          : 'chest',
      'equipment': exercise.equipment.name,
      'category': 'compound_strength',
      'instructions_en': exercise.instructionsEn,
      'instructions_tr': exercise.instructionsTr,
    };

    final resp = await _client.post('/api/v1/workouts/exercises', body: payload);
    if (resp is Map<String, dynamic> && resp['id'] is String) {
      final newId = resp['id'] as String;
      _cachedExercises[newId] = Exercise(
        id: newId,
        nameEn: exercise.nameEn,
        nameTr: exercise.nameTr,
        muscleGroups: exercise.muscleGroups,
        equipment: exercise.equipment,
        category: exercise.category,
        instructionsEn: exercise.instructionsEn,
        instructionsTr: exercise.instructionsTr,
        imageAssetRef: exercise.imageAssetRef,
        isDevelopmentMockData: false,
      );
      return newId;
    }

    throw CaloriUnprocessableEntityException(
      statusCode: 422,
      message: 'Failed to resolve valid UUID for exercise: ${exercise.nameEn}',
    );
  }

  @override
  Future<void> saveActiveSession(WorkoutSession? session) async {
    if (session == null) {
      // User cancelled / discarded active session
      if (_activeSessionId != null) {
        try {
          await _client.post('/api/v1/workouts/sessions/$_activeSessionId/discard');
        } catch (_) {}
      } else {
        // Double-check backend for any orphan in-progress session
        try {
          final activeList = await _client.get(
            '/api/v1/workouts/sessions',
            queryParameters: {'status': 'in_progress', 'limit': 1},
          );
          if (activeList is List && activeList.isNotEmpty) {
            final activeId = (activeList.first as Map<String, dynamic>)['id'] as String?;
            if (activeId != null) {
              await _client.post('/api/v1/workouts/sessions/$activeId/discard');
            }
          }
        } catch (_) {}
      }
      _activeSessionId = null;
      _remoteExerciseIds.clear();
      _remoteSetIds.clear();
      return;
    }

    // Starting new session or updating existing session
    if (_activeSessionId == null) {
      // Check if backend already has an active session
      final activeList = await _client.get(
        '/api/v1/workouts/sessions',
        queryParameters: {'status': 'in_progress', 'limit': 1},
      );
      if (activeList is List && activeList.isNotEmpty) {
        final existingId = (activeList.first as Map<String, dynamic>)['id'] as String?;
        if (existingId != null) {
          _activeSessionId = existingId;
        }
      }
    }

    if (_activeSessionId == null) {
      // Create active session
      final startPayload = {
        'title': session.titleEn.isNotEmpty ? session.titleEn : 'Workout Session',
        'started_at': session.startTime.toUtc().toIso8601String(),
        if (session.notes != null) 'notes': session.notes,
      };

      final startResp = await _client.post(
        '/api/v1/workouts/sessions',
        body: startPayload,
      );

      if (startResp is Map<String, dynamic> && startResp['id'] is String) {
        _activeSessionId = startResp['id'] as String;
      } else {
        throw CaloriUnprocessableEntityException(
          statusCode: 422,
          message: 'Failed to start active workout session on backend.',
        );
      }
    } else {
      // Update session metadata
      await _client.patch(
        '/api/v1/workouts/sessions/$_activeSessionId',
        body: {
          'title': session.titleEn.isNotEmpty ? session.titleEn : 'Workout Session',
          'active_duration_seconds': session.durationMinutes * 60,
          if (session.notes != null) 'notes': session.notes,
        },
      );
    }

    // Sync session exercises and sets
    for (var i = 0; i < session.exercises.length; i++) {
      final ex = session.exercises[i];
      var remoteExId = _remoteExerciseIds[ex.id];

      if (remoteExId == null) {
        final validExUuid = await _ensureValidExerciseUuid(ex.exercise);
        final addExResp = await _client.post(
          '/api/v1/workouts/sessions/$_activeSessionId/exercises',
          body: {
            'exercise_id': validExUuid,
            'order_index': i,
            if (ex.notes != null) 'notes': ex.notes,
          },
        );

        if (addExResp is Map<String, dynamic> && addExResp['id'] is String) {
          remoteExId = addExResp['id'] as String;
          _remoteExerciseIds[ex.id] = remoteExId;
        }
      }

      if (remoteExId != null) {
        for (final s in ex.sets) {
          final remoteSetId = _remoteSetIds[s.id];
          if (remoteSetId == null) {
            final addSetResp = await _client.post(
              '/api/v1/workouts/session-exercises/$remoteExId/sets',
              body: {
                'set_number': s.setNumber,
                'weight_kg': s.weightKg,
                'reps': s.reps,
                if (s.rpe != null) 'rpe': s.rpe,
                'is_completed': s.isCompleted,
              },
            );
            if (addSetResp is Map<String, dynamic> && addSetResp['id'] is String) {
              _remoteSetIds[s.id] = addSetResp['id'] as String;
            }
          } else {
            await _client.patch(
              '/api/v1/workouts/sets/$remoteSetId',
              body: {
                'weight_kg': s.weightKg,
                'reps': s.reps,
                if (s.rpe != null) 'rpe': s.rpe,
                'is_completed': s.isCompleted,
              },
            );
          }
        }
      }
    }
  }

  @override
  Future<List<WorkoutSession>> completeAndRecordSession(
    WorkoutSession completedSession,
  ) async {
    // If not saved on backend yet, save active session first
    if (_activeSessionId == null) {
      await saveActiveSession(completedSession);
    }

    final sessionId = _activeSessionId;
    if (sessionId == null) {
      throw CaloriUnprocessableEntityException(
        statusCode: 422,
        message: 'No active workout session found to complete.',
      );
    }

    // Complete session
    await _client.post(
      '/api/v1/workouts/sessions/$sessionId/complete',
      body: {
        'active_duration_seconds': completedSession.durationMinutes * 60,
        if (completedSession.notes != null) 'notes': completedSession.notes,
      },
    );

    // Reset active session state
    _activeSessionId = null;
    _remoteExerciseIds.clear();
    _remoteSetIds.clear();

    // Fetch and return fresh completed history
    return getCompletedSessions();
  }

  @override
  Future<List<WorkoutSession>> clearHistory() async {
    final response = await _client.get(
      '/api/v1/workouts/sessions',
      queryParameters: {'status': 'completed', 'limit': 100},
    );

    if (response is List) {
      final deleteFutures = response.map((item) async {
        if (item is Map<String, dynamic> && item['id'] is String) {
          try {
            await _client.delete('/api/v1/workouts/sessions/${item['id']}');
          } catch (_) {}
        }
      });
      await Future.wait(deleteFutures);
    }

    return const <WorkoutSession>[];
  }

  @override
  Future<List<WorkoutSession>> restoreSampleHistory() async {
    // Production remote repository does not populate fake mock sessions into live user database.
    // Returns actual persisted completed sessions.
    return getCompletedSessions();
  }
}
