import 'package:flutter/foundation.dart';

import 'companion_models.dart';
import 'kibo_action_models.dart';

/// Author role for a single message inside a Kibo chat session.
enum KiboChatRole {
  user,
  assistant,
}

/// Explicit lifecycle state for the Kibo chat controller.
enum KiboChatStatus {
  empty,
  idle,
  loading,
  success,
  error,
}

/// Deterministic intents recognized by the local Kibo conversation engine.
enum KiboIntent {
  greeting,
  nutritionSummary,
  macros,
  water,
  activity,
  workout,
  weightTrend,
  calorieTarget,
  generalFitness,
  outOfScope,
  safetyRefusal,
}

/// Immutable chat message displayed inside the Kibo conversation timeline.
@immutable
class KiboChatMessage {
  const KiboChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.intent,
    this.isWelcome = false,
    this.isMockResponse = false,
    this.languageCode = 'en',
    this.recommendedAnimationState,
    this.recommendedExpression,
    this.proposedActions = const <KiboProposedAction>[],
  });

  final String id;
  final KiboChatRole role;
  final String content;
  final DateTime createdAt;
  final KiboIntent? intent;
  final bool isWelcome;
  final bool isMockResponse;
  final String languageCode;
  final KiboAnimationState? recommendedAnimationState;
  final KiboFacialExpression? recommendedExpression;
  final List<KiboProposedAction> proposedActions;

  bool get isUser => role == KiboChatRole.user;
  bool get isAssistant => role == KiboChatRole.assistant;

  KiboChatMessage copyWith({
    List<KiboProposedAction>? proposedActions,
  }) {
    return KiboChatMessage(
      id: id,
      role: role,
      content: content,
      createdAt: createdAt,
      intent: intent,
      isWelcome: isWelcome,
      isMockResponse: isMockResponse,
      languageCode: languageCode,
      recommendedAnimationState: recommendedAnimationState,
      recommendedExpression: recommendedExpression,
      proposedActions: proposedActions ?? this.proposedActions,
    );
  }
}

/// Immutable, PII-free snapshot of real CALORI user data assembled from existing
/// Riverpod repositories/controllers.
///
/// Strict data rules:
/// - Only confirmed nutrition records contribute to totals; unconfirmed AI drafts
///   are never added to calories or macros.
/// - Missing data stays `null` (never fabricated as zero or confirmed rest).
/// - Read-only view of calorie targets and energy estimates (never recalculates).
@immutable
class KiboUserContextSnapshot {
  const KiboUserContextSnapshot({
    this.languageCode = 'en',
    this.isOfflineDevelopmentMode = false,
    this.confirmedMealsCount = 0,
    this.confirmedCaloriesKcal,
    this.confirmedProteinGrams,
    this.confirmedCarbsGrams,
    this.confirmedFatGrams,
    this.hasUnconfirmedAiDraft = false,
    this.nutritionLoggingStatus = 'no_records',
    this.waterIntakeMl,
    this.calorieTargetKcal,
    this.proteinTargetGrams,
    this.todayActivitiesCount = 0,
    this.todayActivityMinutes,
    this.todayWalkingMinutes,
    this.todayCardioMinutes,
    this.todayResistanceMinutes,
    this.todaySportMinutes,
    this.todayOtherMinutes,
    this.todayActivityLabels = const [],
    this.todayWorkoutSessionsCount = 0,
    this.todayWorkoutCompletedSets = 0,
    this.todayWorkoutVolumeKg = 0.0,
    this.weeklyWorkoutSessionsCount = 0,
    this.weeklyWorkoutCompletedSets = 0,
    this.weeklyWorkoutVolumeKg = 0.0,
    this.hasActiveWorkout = false,
    this.personalRecordsCount = 0,
    this.weightMeasurementsCount = 0,
    this.latestWeightKg,
    this.previousWeightKg,
    this.weeklyAverageWeightKg,
    this.weightPeriodChangeKg,
    this.hasSufficientWeightTrend = false,
    this.targetWeightKg,
    this.primaryGoalLabelEn,
    this.primaryGoalLabelTr,
    this.energyEstimateKcal,
    this.hasPendingCalorieRecommendation = false,
    this.proposedCalorieTargetKcal,
    this.personality = KiboCommunicationPersonality.friendly,
  });

  final String languageCode;
  final bool isOfflineDevelopmentMode;

  // Confirmed nutrition
  final int confirmedMealsCount;
  final double? confirmedCaloriesKcal;
  final double? confirmedProteinGrams;
  final double? confirmedCarbsGrams;
  final double? confirmedFatGrams;
  final bool hasUnconfirmedAiDraft;
  final String nutritionLoggingStatus;
  final int? waterIntakeMl;

  // Targets (read-only, nullable when not configured)
  final double? calorieTargetKcal;
  final double? proteinTargetGrams;

  // Daily activity (empty/null never implies zero activity or rest)
  final int todayActivitiesCount;
  final int? todayActivityMinutes;
  final int? todayWalkingMinutes;
  final int? todayCardioMinutes;
  final int? todayResistanceMinutes;
  final int? todaySportMinutes;
  final int? todayOtherMinutes;
  final List<String> todayActivityLabels;

  // Workouts
  final int todayWorkoutSessionsCount;
  final int todayWorkoutCompletedSets;
  final double todayWorkoutVolumeKg;
  final int weeklyWorkoutSessionsCount;
  final int weeklyWorkoutCompletedSets;
  final double weeklyWorkoutVolumeKg;
  final bool hasActiveWorkout;
  final int personalRecordsCount;

  // Weight & Goal & Energy Estimate (read-only)
  final int weightMeasurementsCount;
  final double? latestWeightKg;
  final double? previousWeightKg;
  final double? weeklyAverageWeightKg;
  final double? weightPeriodChangeKg;
  final bool hasSufficientWeightTrend;
  final double? targetWeightKg;
  final String? primaryGoalLabelEn;
  final String? primaryGoalLabelTr;
  final double? energyEstimateKcal;
  final bool hasPendingCalorieRecommendation;
  final double? proposedCalorieTargetKcal;

  // Companion preference
  final KiboCommunicationPersonality personality;

  bool get hasConfirmedMeals =>
      confirmedMealsCount > 0 && confirmedCaloriesKcal != null;

  bool get hasWaterLogged => waterIntakeMl != null && waterIntakeMl! > 0;

  bool get hasTodayActivity =>
      todayActivitiesCount > 0 &&
      todayActivityMinutes != null &&
      todayActivityMinutes! > 0;
}

/// Output produced by the local deterministic Kibo conversation engine.
@immutable
class KiboEngineResponse {
  const KiboEngineResponse({
    required this.content,
    required this.intent,
    required this.languageCode,
    required this.recommendedAnimationState,
    required this.recommendedExpression,
    this.isMockResponse = true,
  });

  final String content;
  final KiboIntent intent;
  final String languageCode;
  final KiboAnimationState recommendedAnimationState;
  final KiboFacialExpression recommendedExpression;
  final bool isMockResponse;
}

/// Abstract contract for generating Kibo replies locally (testable & injectable).
abstract interface class KiboConversationEnginePort {
  Future<KiboEngineResponse> generateReply({
    required String userMessage,
    required KiboUserContextSnapshot context,
    required List<KiboChatMessage> history,
  });
}
