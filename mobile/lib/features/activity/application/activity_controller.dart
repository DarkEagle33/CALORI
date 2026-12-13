import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../domain/activity_models.dart';
import '../domain/activity_repository.dart';
import '../domain/remote_activity_repository.dart';

/// Immutable state representing Daily Activity logging and history.
@immutable
class DailyActivityState {
  const DailyActivityState({
    required this.selectedDateKey,
    this.activities = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final String selectedDateKey; // 'YYYY-MM-DD'
  final List<DailyActivity> activities;
  final bool isLoading;
  final String? errorMessage;

  int get totalDurationMinutes =>
      activities.fold(0, (sum, item) => sum + item.durationMinutes);

  int get walkingMinutes => activities
      .where((a) => a.category == ActivityCategory.walking)
      .fold(0, (sum, item) => sum + item.durationMinutes);

  int get cardioMinutes => activities
      .where((a) => a.category == ActivityCategory.cardio)
      .fold(0, (sum, item) => sum + item.durationMinutes);

  int get resistanceMinutes => activities
      .where((a) => a.category == ActivityCategory.resistance)
      .fold(0, (sum, item) => sum + item.durationMinutes);

  int get sportMinutes => activities
      .where((a) => a.category == ActivityCategory.sport)
      .fold(0, (sum, item) => sum + item.durationMinutes);

  int get otherMinutes => activities
      .where((a) => a.category == ActivityCategory.other)
      .fold(0, (sum, item) => sum + item.durationMinutes);

  DailyActivityState copyWith({
    String? selectedDateKey,
    List<DailyActivity>? activities,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DailyActivityState(
      selectedDateKey: selectedDateKey ?? this.selectedDateKey,
      activities: activities ?? this.activities,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Provider resolving the appropriate [ActivityRepository] based on the active repository target.
final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);

  switch (target) {
    case RepositoryTargetType.localMock:
      return LocalDevelopmentActivityRepository(seedInitialData: true);
    case RepositoryTargetType.remoteApi:
      return RemoteDailyActivityRepository(ref.watch(caloriApiClientProvider));
    case RepositoryTargetType.unauthenticatedBlock:
      throw const CaloriUnauthenticatedRepositoryAccessException(
        'Cannot access ActivityRepository while unauthenticated when Development Mode is disabled.',
      );
  }
});

/// Controller managing Daily Activity state, date switching, and CRUD operations.
class ActivityController extends StateNotifier<DailyActivityState> {
  ActivityController({
    required this.repository,
    String? initialDateKey,
  }) : super(DailyActivityState(
          selectedDateKey: initialDateKey ??
              DateTime.now().toIso8601String().substring(0, 10),
        )) {
    loadActivitiesForDate(state.selectedDateKey);
  }

  final ActivityRepository repository;

  /// Changes the currently inspected date key and fetches activities for it.
  Future<void> selectDate(String dateKey) async {
    if (state.selectedDateKey == dateKey && state.activities.isNotEmpty) return;
    state = state.copyWith(selectedDateKey: dateKey, isLoading: true, clearError: true);
    await loadActivitiesForDate(dateKey);
  }

  /// Reloads activities for a specific date key.
  Future<void> loadActivitiesForDate(String dateKey) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await repository.getActivities(dateKey: dateKey);
      if (!mounted) return;
      state = state.copyWith(
        selectedDateKey: dateKey,
        activities: items,
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Creates and records a new activity, then refreshes the active date.
  Future<DailyActivity> createActivity({
    required ActivityCategory category,
    required String activityLabel,
    required int durationMinutes,
    String? dateKey,
    String? sportCode,
    DateTime? startedAt,
    DateTime? endedAt,
    double? grossEnergyKcal,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final targetDate = dateKey ?? state.selectedDateKey;
    try {
      final activity = DailyActivity(
        id: '',
        userId: '',
        dateKey: targetDate,
        category: category,
        sportCode: sportCode,
        activityLabel: activityLabel,
        durationMinutes: durationMinutes,
        startedAt: startedAt,
        endedAt: endedAt,
        grossEnergyKcal: grossEnergyKcal,
      );

      final created = await repository.createActivity(activity);
      await loadActivitiesForDate(targetDate);
      return created;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: e.toString(),
        );
      }
      rethrow;
    }
  }

  /// Updates an existing activity and refreshes the active date.
  Future<DailyActivity> updateActivity(DailyActivity activity) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final updated = await repository.updateActivity(activity);
      await loadActivitiesForDate(state.selectedDateKey);
      return updated;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: e.toString(),
        );
      }
      rethrow;
    }
  }

  /// Deletes an activity and refreshes the active date.
  Future<void> deleteActivity(String id) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await repository.deleteActivity(id);
      await loadActivitiesForDate(state.selectedDateKey);
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: e.toString(),
        );
      }
      rethrow;
    }
  }
}

/// Main Riverpod provider for [ActivityController].
final activityControllerProvider =
    StateNotifierProvider<ActivityController, DailyActivityState>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);

  if (target == RepositoryTargetType.unauthenticatedBlock) {
    return ActivityController(
      repository: LocalDevelopmentActivityRepository(seedInitialData: false),
    );
  }

  final repository = ref.watch(activityRepositoryProvider);
  return ActivityController(repository: repository);
});
