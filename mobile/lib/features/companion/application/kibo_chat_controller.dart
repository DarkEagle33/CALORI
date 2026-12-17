import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/network_providers.dart';
import '../../activity/application/activity_controller.dart';
import '../../analytics/application/analytics_controller.dart';
import '../../analytics/domain/analytics_models.dart';
import '../../auth/application/auth_controller.dart';
import '../../nutrition/application/custom_daily_targets_controller.dart';
import '../../nutrition/application/hydration_settings_controller.dart';
import '../../nutrition/application/nutrition_controller.dart';
import '../../nutrition/domain/nutrition_repository.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../../workout/application/workout_controller.dart';
import '../../workout/domain/workout_repository.dart';
import '../domain/companion_models.dart';
import '../domain/kibo_action_models.dart';
import '../domain/kibo_chat_models.dart';
import '../domain/kibo_local_conversation_engine.dart';
import '../domain/remote_kibo_conversation_engine.dart';
import 'companion_controller.dart';

/// Immutable Riverpod state for a Kibo conversation session.
///
/// Kept in-memory for the active session (no persistent cloud chat storage).
@immutable
class KiboChatState {
  const KiboChatState({
    this.messages = const [],
    this.status = KiboChatStatus.idle,
    this.errorMessage,
    this.lastFailedPrompt,
    this.hasClearedConversation = false,
  });

  final List<KiboChatMessage> messages;
  final KiboChatStatus status;
  final String? errorMessage;
  final String? lastFailedPrompt;
  final bool hasClearedConversation;

  bool get isLoading => status == KiboChatStatus.loading;
  bool get hasError => status == KiboChatStatus.error && errorMessage != null;
  bool get isEmpty => messages.isEmpty;

  KiboChatState copyWith({
    List<KiboChatMessage>? messages,
    KiboChatStatus? status,
    String? errorMessage,
    bool clearError = false,
    String? lastFailedPrompt,
    bool clearLastFailedPrompt = false,
    bool? hasClearedConversation,
  }) {
    return KiboChatState(
      messages: messages ?? this.messages,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastFailedPrompt: clearLastFailedPrompt
          ? null
          : (lastFailedPrompt ?? this.lastFailedPrompt),
      hasClearedConversation:
          hasClearedConversation ?? this.hasClearedConversation,
    );
  }
}

/// Provides the active Kibo conversation engine.
///
/// - Debug + Dev Mode Enabled -> [KiboLocalConversationEngine]
/// - Authenticated -> [RemoteKiboConversationEngine] (`/api/v1/kibo`)
/// - Can be overridden in tests to verify loading, error, and retry states.
final kiboChatEngineProvider = Provider<KiboConversationEnginePort>((ref) {
  final target = ref.watch(repositoryTargetTypeProvider);
  ref.watch(authControllerProvider.select((state) => state.currentUser?.id));
  switch (target) {
    case RepositoryTargetType.localMock:
      return const KiboLocalConversationEngine();
    case RepositoryTargetType.remoteApi:
      return RemoteKiboConversationEngine(ref.watch(caloriApiClientProvider));
    case RepositoryTargetType.unauthenticatedBlock:
      return const KiboLocalConversationEngine();
  }
});

/// Assembles a real, user-scoped [KiboUserContextSnapshot] from existing
/// CALORI Riverpod providers without fabricating missing data or including
/// unconfirmed AI food drafts.
KiboUserContextSnapshot assembleKiboUserContext(
  Ref ref, {
  required String appLocaleCode,
}) {
  final isDevMode = ref.read(caloriDevelopmentModeProvider) && !kReleaseMode;
  final companionState = ref.read(kiboCompanionProvider);

  // 1. Confirmed nutrition & hydration
  int confirmedMealsCount = 0;
  double? confirmedCalories;
  double? confirmedProtein;
  double? confirmedCarbs;
  double? confirmedFat;
  bool hasUnconfirmedAiDraft = false;
  String nutritionLoggingStatus = 'no_records';
  int? waterIntakeMl;
  double? calorieTargetKcal;
  double? proteinTargetGrams;

  try {
    final nutritionState = ref.read(nutritionControllerProvider);
    final summary = nutritionState.dailySummary;
    nutritionLoggingStatus = summary.loggingStatus;

    // Strictly count only confirmed MealItems; unconfirmed items and activeAiEstimate are excluded.
    for (final meal in summary.orderedMeals) {
      confirmedMealsCount += meal.confirmedItems.length;
    }
    if (confirmedMealsCount > 0) {
      final totals = summary.dailyTotals;
      confirmedCalories = totals.caloriesKcal;
      confirmedProtein = totals.proteinGrams;
      confirmedCarbs = totals.carbsGrams;
      confirmedFat = totals.fatGrams;
    }

    hasUnconfirmedAiDraft = nutritionState.activeAiEstimate != null ||
        summary.orderedMeals.any(
          (meal) => meal.items.any((item) => !item.isConfirmed),
        );

    if (summary.waterIntakeMl > 0) {
      waterIntakeMl = summary.waterIntakeMl;
    }
    calorieTargetKcal = summary.optionalCalorieTargetKcal;
    proteinTargetGrams = summary.optionalProteinTargetGrams;
  } catch (_) {
    // Provider unavailable (e.g., unauthenticated): leave fields null.
  }

  // 2. Daily activity records (empty never implies zero activity or rest)
  int todayActivitiesCount = 0;
  int? todayActivityMinutes;
  int? todayWalkingMinutes;
  int? todayCardioMinutes;
  int? todayResistanceMinutes;
  int? todaySportMinutes;
  int? todayOtherMinutes;
  List<String> todayActivityLabels = const [];

  try {
    final activityState = ref.read(activityControllerProvider);
    if (activityState.activities.isNotEmpty) {
      todayActivitiesCount = activityState.activities.length;
      todayActivityMinutes = activityState.totalDurationMinutes;
      todayWalkingMinutes = activityState.walkingMinutes;
      todayCardioMinutes = activityState.cardioMinutes;
      todayResistanceMinutes = activityState.resistanceMinutes;
      todaySportMinutes = activityState.sportMinutes;
      todayOtherMinutes = activityState.otherMinutes;
      todayActivityLabels = activityState.activities
          .map((a) => a.activityLabel)
          .where((l) => l.trim().isNotEmpty)
          .toList(growable: false);
    }
  } catch (_) {}

  // 3. Workout history & active session
  int todayWorkoutSessions = 0;
  int todayWorkoutSets = 0;
  double todayWorkoutVolume = 0.0;
  int weeklyWorkoutSessions = 0;
  int weeklyWorkoutSets = 0;
  double weeklyWorkoutVolume = 0.0;
  bool hasActiveWorkout = false;
  int personalRecordsCount = 0;

  try {
    final workoutState = ref.read(workoutControllerProvider);
    todayWorkoutSessions = workoutState.todaySummary.totalSessions;
    todayWorkoutSets = workoutState.todaySummary.totalCompletedSets;
    todayWorkoutVolume = workoutState.todaySummary.totalVolumeKg;
    weeklyWorkoutSessions = workoutState.weeklySummary.totalSessions;
    weeklyWorkoutSets = workoutState.weeklySummary.totalCompletedSets;
    weeklyWorkoutVolume = workoutState.weeklySummary.totalVolumeKg;
    hasActiveWorkout = workoutState.activeSession != null;
    personalRecordsCount = workoutState.personalRecords.length;
  } catch (_) {}

  // 4. Weight trend, energy estimate (read-only), and onboarding goal
  int weightCount = 0;
  double? latestWeightKg;
  double? previousWeightKg;
  double? weeklyAverageWeightKg;
  double? weightPeriodChangeKg;
  bool hasSufficientWeightTrend = false;
  double? targetWeightKg;
  String? primaryGoalLabelEn;
  String? primaryGoalLabelTr;
  double? energyEstimateKcal;
  bool hasPendingRecommendation = false;
  double? proposedTargetKcal;

  try {
    final analyticsState = ref.read(analyticsControllerProvider);
    weightCount = analyticsState.weightTrend.measurementCount;
    latestWeightKg = analyticsState.weightTrend.latestWeightKg;
    previousWeightKg = analyticsState.weightTrend.previousWeightKg;
    weeklyAverageWeightKg = analyticsState.weightTrend.weeklyAverageWeightKg;
    weightPeriodChangeKg = analyticsState.weightTrend.periodChangeKg;
    hasSufficientWeightTrend =
        analyticsState.weightTrend.hasSufficientDataForTrend;
    energyEstimateKcal = analyticsState.energyEstimate?.estimatedExpenditureKcal;

    final rec = analyticsState.activeRecommendation;
    if (rec != null && rec.status == RecommendationStatus.pendingUserApproval) {
      hasPendingRecommendation = true;
      proposedTargetKcal = rec.proposedTargetKcal;
    }
  } catch (_) {}

  try {
    final onboardingState = ref.read(onboardingControllerProvider);
    final record = onboardingState.completedRecord;
    if (record != null) {
      latestWeightKg ??= record.bodyMeasurements.currentWeightKg;
      targetWeightKg = record.fitnessGoalPreferences.targetWeightKg;
      final goal = record.fitnessGoalPreferences.primaryGoal;
      primaryGoalLabelEn = switch (goal) {
        FitnessGoalType.loseWeight => 'Lose weight',
        FitnessGoalType.maintainWeight => 'Maintain weight',
        FitnessGoalType.gainWeight => 'Gain weight',
        FitnessGoalType.buildMuscle => 'Build muscle',
        FitnessGoalType.improveGeneralFitness => 'Improve general fitness',
      };
      primaryGoalLabelTr = switch (goal) {
        FitnessGoalType.loseWeight => 'Kilo vermek',
        FitnessGoalType.maintainWeight => 'Kiloyu korumak',
        FitnessGoalType.gainWeight => 'Kilo almak',
        FitnessGoalType.buildMuscle => 'Kas kazanmak',
        FitnessGoalType.improveGeneralFitness => 'Genel fitness geliştirmek',
      };
    }
  } catch (_) {}

  return KiboUserContextSnapshot(
    languageCode: appLocaleCode,
    isOfflineDevelopmentMode: isDevMode,
    confirmedMealsCount: confirmedMealsCount,
    confirmedCaloriesKcal: confirmedCalories,
    confirmedProteinGrams: confirmedProtein,
    confirmedCarbsGrams: confirmedCarbs,
    confirmedFatGrams: confirmedFat,
    hasUnconfirmedAiDraft: hasUnconfirmedAiDraft,
    nutritionLoggingStatus: nutritionLoggingStatus,
    waterIntakeMl: waterIntakeMl,
    calorieTargetKcal: calorieTargetKcal,
    proteinTargetGrams: proteinTargetGrams,
    todayActivitiesCount: todayActivitiesCount,
    todayActivityMinutes: todayActivityMinutes,
    todayWalkingMinutes: todayWalkingMinutes,
    todayCardioMinutes: todayCardioMinutes,
    todayResistanceMinutes: todayResistanceMinutes,
    todaySportMinutes: todaySportMinutes,
    todayOtherMinutes: todayOtherMinutes,
    todayActivityLabels: todayActivityLabels,
    todayWorkoutSessionsCount: todayWorkoutSessions,
    todayWorkoutCompletedSets: todayWorkoutSets,
    todayWorkoutVolumeKg: todayWorkoutVolume,
    weeklyWorkoutSessionsCount: weeklyWorkoutSessions,
    weeklyWorkoutCompletedSets: weeklyWorkoutSets,
    weeklyWorkoutVolumeKg: weeklyWorkoutVolume,
    hasActiveWorkout: hasActiveWorkout,
    personalRecordsCount: personalRecordsCount,
    weightMeasurementsCount: weightCount,
    latestWeightKg: latestWeightKg,
    previousWeightKg: previousWeightKg,
    weeklyAverageWeightKg: weeklyAverageWeightKg,
    weightPeriodChangeKg: weightPeriodChangeKg,
    hasSufficientWeightTrend: hasSufficientWeightTrend,
    targetWeightKg: targetWeightKg,
    primaryGoalLabelEn: primaryGoalLabelEn,
    primaryGoalLabelTr: primaryGoalLabelTr,
    energyEstimateKcal: energyEstimateKcal,
    hasPendingCalorieRecommendation: hasPendingRecommendation,
    proposedCalorieTargetKcal: proposedTargetKcal,
    personality: companionState.preferences.personality,
  );
}

/// Riverpod controller managing Kibo chat conversation history, submission
/// guards, real-context assembly, and error/retry transitions.
class KiboChatController extends StateNotifier<KiboChatState> {
  KiboChatController({
    required this.ref,
    required this.engine,
  }) : super(const KiboChatState());

  final Ref ref;
  final KiboConversationEnginePort engine;
  int _messageSeq = 0;

  String _nextId(String prefix) {
    _messageSeq += 1;
    return '${prefix}_$_messageSeq';
  }

  /// Sends a user message to Kibo, preventing empty or duplicate submissions.
  Future<void> sendMessage(
    String rawText, {
    required String appLocaleCode,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || state.isLoading) {
      return;
    }

    final userMessage = KiboChatMessage(
      id: _nextId('user'),
      role: KiboChatRole.user,
      content: trimmed,
      createdAt: DateTime.now(),
      languageCode: appLocaleCode,
    );

    final priorHistory = List<KiboChatMessage>.unmodifiable(state.messages);
    state = state.copyWith(
      messages: [...state.messages, userMessage],
      status: KiboChatStatus.loading,
      clearError: true,
      clearLastFailedPrompt: true,
      hasClearedConversation: false,
    );

    await _generateAssistantReply(
      promptText: trimmed,
      history: priorHistory,
      appLocaleCode: appLocaleCode,
    );
  }

  /// Retries the most recently failed prompt without duplicating the user bubble.
  Future<void> retryLastMessage({required String appLocaleCode}) async {
    final failedPrompt = state.lastFailedPrompt;
    if (failedPrompt == null || failedPrompt.trim().isEmpty || state.isLoading) {
      return;
    }

    final priorHistory = state.messages.length > 1
        ? state.messages.sublist(0, state.messages.length - 1)
        : const <KiboChatMessage>[];

    state = state.copyWith(
      status: KiboChatStatus.loading,
      clearError: true,
      clearLastFailedPrompt: true,
    );

    await _generateAssistantReply(
      promptText: failedPrompt,
      history: priorHistory,
      appLocaleCode: appLocaleCode,
    );
  }

  Future<void> _generateAssistantReply({
    required String promptText,
    required List<KiboChatMessage> history,
    required String appLocaleCode,
  }) async {
    try {
      ref
          .read(kiboCompanionProvider.notifier)
          .setAnimationState(KiboAnimationState.thinking);

      final contextSnapshot = assembleKiboUserContext(
        ref,
        appLocaleCode: appLocaleCode,
      );

      // Parse any confirmable in-app actions (meals, workouts, water, targets)
      final availableFoods = (() {
        try {
          final results = ref.read(nutritionControllerProvider).searchResults;
          return results.isNotEmpty
              ? results
              : LocalDevelopmentNutritionRepository.devCatalogFoods;
        } catch (_) {
          return LocalDevelopmentNutritionRepository.devCatalogFoods;
        }
      })();
      final availableExercises = (() {
        try {
          final results = ref.read(workoutControllerProvider).filteredExercises;
          return results.isNotEmpty
              ? results
              : LocalDevelopmentWorkoutRepository.devExerciseCatalog;
        } catch (_) {
          return LocalDevelopmentWorkoutRepository.devExerciseCatalog;
        }
      })();

      final proposedActions = KiboActionParser.parseUserMessage(
        rawMessage: promptText,
        availableFoods: availableFoods,
        availableExercises: availableExercises,
      );

      KiboEngineResponse response;
      if (proposedActions.isNotEmpty &&
          engine is RemoteKiboConversationEngine) {
        // Respond immediately with confirmable action cards so meal/workout/water/target
        // commands never time out waiting on a cold-starting or busy remote LLM.
        final isTrLocale = appLocaleCode.toLowerCase().startsWith('tr');
        response = KiboEngineResponse(
          content: isTrLocale
              ? 'Harika! Aşağıdaki güncellemeleri senin için hazırladım. Onaylamak için karta dokunman yeterli.'
              : 'Got it! I prepared the updates below for you — tap to confirm and apply.',
          intent: KiboIntent.generalFitness,
          languageCode: appLocaleCode,
          recommendedAnimationState: KiboAnimationState.encouraging,
          recommendedExpression: KiboFacialExpression.cheerful,
          isMockResponse: false,
        );
      } else {
        try {
          response = await engine.generateReply(
            userMessage: promptText,
            context: contextSnapshot,
            history: history,
          );
        } catch (remoteErr) {
          if (engine is RemoteKiboConversationEngine) {
            // Graceful local fallback using real confirmed user data when the remote
            // backend times out, is waking up, or Gemini is temporarily unavailable.
            debugPrint(
              'Kibo remote engine failed ($remoteErr); falling back to local grounded engine.',
            );
            response = await const KiboLocalConversationEngine(
              simulatedLatency: Duration.zero,
            ).generateReply(
              userMessage: promptText,
              context: contextSnapshot,
              history: history,
            );
          } else {
            rethrow;
          }
        }
      }

      if (!mounted) return;

      final isTr = response.languageCode.toLowerCase().startsWith('tr');
      final effectiveContent = proposedActions.isNotEmpty &&
              (response.intent == KiboIntent.outOfScope ||
                  response.intent == KiboIntent.generalFitness)
          ? (isTr
              ? 'Harika! Aşağıdaki güncellemeleri senin için hazırladım. Onaylamak için karta dokunman yeterli.'
              : 'Got it! I prepared the updates below for you — tap to confirm and apply.')
          : response.content;

      final assistantMessage = KiboChatMessage(
        id: _nextId('kibo'),
        role: KiboChatRole.assistant,
        content: effectiveContent,
        createdAt: DateTime.now(),
        intent: response.intent,
        isMockResponse: response.isMockResponse,
        languageCode: response.languageCode,
        recommendedAnimationState: proposedActions.isNotEmpty
            ? KiboAnimationState.encouraging
            : response.recommendedAnimationState,
        recommendedExpression: response.recommendedExpression,
        proposedActions: proposedActions,
      );

      ref
          .read(kiboCompanionProvider.notifier)
          .setAnimationState(response.recommendedAnimationState);

      state = state.copyWith(
        messages: [...state.messages, assistantMessage],
        status: KiboChatStatus.success,
        clearError: true,
        clearLastFailedPrompt: true,
      );
    } catch (err) {
      if (!mounted) return;
      final isTr = appLocaleCode.toLowerCase().startsWith('tr');
      state = state.copyWith(
        status: KiboChatStatus.error,
        errorMessage: isTr
            ? 'Kibo şu anda yanıt üretemedi. Lütfen tekrar dene.'
            : 'Kibo could not generate a response right now. Please try again.',
        lastFailedPrompt: promptText,
      );
    }
  }

  /// Restores persisted remote Kibo conversation history when using the backend engine.
  Future<void> restoreRemoteHistory() async {
    final currentEngine = engine;
    if (currentEngine is! RemoteKiboConversationEngine) return;
    if (state.messages.isNotEmpty || state.hasClearedConversation) return;
    try {
      final restored = await currentEngine.loadLatestConversation();
      if (!mounted || restored.isEmpty) return;
      state = state.copyWith(
        messages: restored,
        status: KiboChatStatus.success,
        clearError: true,
      );
    } catch (_) {
      // Non-fatal: user can still start a new conversation cleanly.
    }
  }

  /// Executes a user-confirmed [KiboProposedAction] against the corresponding
  /// CALORI controller (nutrition, hydration, workout, or daily targets).
  Future<bool> executeProposedAction({
    required String messageId,
    required String actionId,
  }) async {
    KiboProposedAction? targetAction;
    for (final msg in state.messages) {
      if (msg.id == messageId) {
        for (final action in msg.proposedActions) {
          if (action.id == actionId) {
            targetAction = action;
            break;
          }
        }
      }
    }
    if (targetAction == null || targetAction.status != KiboActionStatus.pending) {
      return false;
    }

    _updateActionStatus(messageId, actionId, KiboActionStatus.applying);

    var success = false;
    try {
      switch (targetAction.type) {
        case KiboActionType.logMeal:
          if (targetAction.food != null &&
              targetAction.portionGrams != null &&
              targetAction.mealCategory != null) {
            success = await ref
                .read(nutritionControllerProvider.notifier)
                .addFoodToMeal(
                  food: targetAction.food!,
                  portionGrams: targetAction.portionGrams!,
                  category: targetAction.mealCategory!,
                );
          } else if (targetAction.quickCaloriesKcal != null &&
              targetAction.mealCategory != null) {
            success = await ref
                .read(nutritionControllerProvider.notifier)
                .addQuickCalorieEntry(
                  caloriesKcal: targetAction.quickCaloriesKcal!,
                  category: targetAction.mealCategory!,
                  label: targetAction.quickMealLabel ?? '',
                );
          }
        case KiboActionType.logWater:
          final delta = targetAction.waterDeltaMl ?? 250;
          final hydrationSettings = ref.read(hydrationSettingsProvider);
          final targetMl = hydrationSettings.resolveEffectiveTargetMl();
          final dateKey = ref.read(nutritionControllerProvider).selectedDateKey;
          final newTotal = await ref
              .read(nutritionControllerProvider.notifier)
              .addWaterMl(delta, targetMl: targetMl);
          if (newTotal != null) {
            await ref.read(hydrationSettingsProvider.notifier).recordIntakeEvent(
                  dateKey: dateKey,
                  amountMl: delta,
                  newTotalMl: newTotal,
                  effectiveTargetMl: targetMl,
                  label: 'Kibo',
                );
            success = true;
          }
        case KiboActionType.logWorkoutExercise:
          if (targetAction.exercise != null) {
            ref.read(workoutControllerProvider.notifier).logExerciseWithSets(
                  exercise: targetAction.exercise!,
                  setsCount: targetAction.setsCount ?? 3,
                  reps: targetAction.reps ?? 10,
                  weightKg: targetAction.weightKg ?? 0.0,
                  markCompleted: targetAction.markSetsCompleted,
                );
            success = true;
          }
        case KiboActionType.updateHydrationTarget:
          if (targetAction.newWaterTargetMl != null) {
            await ref.read(hydrationSettingsProvider.notifier).setCustomTarget(
                  enabled: true,
                  targetMl: targetAction.newWaterTargetMl!,
                );
            success = true;
          }
        case KiboActionType.toggleActiveDayBoost:
          if (targetAction.activeDayBoostEnabled != null) {
            await ref
                .read(customDailyTargetsProvider.notifier)
                .setActiveDayBoost(targetAction.activeDayBoostEnabled!);
            success = true;
          }
      }
    } catch (_) {
      success = false;
    }

    if (!mounted) return success;
    _updateActionStatus(
      messageId,
      actionId,
      success ? KiboActionStatus.applied : KiboActionStatus.pending,
    );
    if (success) {
      ref
          .read(kiboCompanionProvider.notifier)
          .setAnimationState(KiboAnimationState.happy);
    }
    return success;
  }

  /// Dismisses a proposed action card without applying changes.
  void dismissProposedAction({
    required String messageId,
    required String actionId,
  }) {
    _updateActionStatus(messageId, actionId, KiboActionStatus.dismissed);
  }

  void _updateActionStatus(
    String messageId,
    String actionId,
    KiboActionStatus nextStatus,
  ) {
    final updatedMessages = state.messages.map((msg) {
      if (msg.id != messageId) return msg;
      final updatedActions = msg.proposedActions
          .map((a) => a.id == actionId ? a.copyWith(status: nextStatus) : a)
          .toList(growable: false);
      return msg.copyWith(proposedActions: updatedActions);
    }).toList(growable: false);
    state = state.copyWith(messages: updatedMessages);
  }

  /// Clears all messages in the current session and resets to the empty state.
  void clearConversation() {
    final currentEngine = engine;
    if (currentEngine is RemoteKiboConversationEngine) {
      unawaited(currentEngine.clearRemoteConversation());
    }
    state = const KiboChatState(
      messages: [],
      status: KiboChatStatus.empty,
      hasClearedConversation: true,
    );
  }
}

/// Global Riverpod provider preserving the active Kibo conversation.
final kiboChatControllerProvider =
    StateNotifierProvider<KiboChatController, KiboChatState>((ref) {
  final engine = ref.watch(kiboChatEngineProvider);
  final controller = KiboChatController(
    ref: ref,
    engine: engine,
  );
  if (engine is RemoteKiboConversationEngine) {
    Future.microtask(() => controller.restoreRemoteHistory());
  }
  return controller;
});
