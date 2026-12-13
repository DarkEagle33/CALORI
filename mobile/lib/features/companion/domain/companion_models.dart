import 'package:flutter/foundation.dart';

import '../../../core/localization/app_localizations.dart';

/// Approved six animation states for Kibo's Rive state machine.
enum KiboAnimationState {
  idle('idle'),
  happy('happy'),
  thinking('thinking'),
  workout('workout'),
  resting('resting'),
  encouraging('encouraging');

  const KiboAnimationState(this.stateMachineKey);

  final String stateMachineKey;
}

/// Facial expression states decoupled from body animation state.
enum KiboFacialExpression {
  neutral,
  cheerful,
  curious,
  focused,
  calm,
  motivating,
}

/// Configurable interaction frequency for Kibo companion reactions.
enum KiboInteractionFrequency {
  balanced('balanced'),
  minimal('minimal'),
  active('active');

  const KiboInteractionFrequency(this.storageKey);

  final String storageKey;

  static KiboInteractionFrequency fromStorageKey(String? key) {
    for (final value in KiboInteractionFrequency.values) {
      if (value.storageKey == key) {
        return value;
      }
    }
    return KiboInteractionFrequency.balanced;
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case KiboInteractionFrequency.balanced:
        return l10n.profileKiboFreqBalanced;
      case KiboInteractionFrequency.minimal:
        return l10n.profileKiboFreqMinimal;
      case KiboInteractionFrequency.active:
        return l10n.profileKiboFreqActive;
    }
  }
}

/// Configurable communication personality for Kibo companion messages and expressions.
enum KiboCommunicationPersonality {
  friendly('friendly'),
  analytical('analytical'),
  energetic('energetic'),
  supportive('supportive');

  const KiboCommunicationPersonality(this.storageKey);

  final String storageKey;

  static KiboCommunicationPersonality fromStorageKey(String? key) {
    for (final value in KiboCommunicationPersonality.values) {
      if (value.storageKey == key) {
        return value;
      }
    }
    return KiboCommunicationPersonality.friendly;
  }

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case KiboCommunicationPersonality.friendly:
        return l10n.profileKiboPersonalityFriendly;
      case KiboCommunicationPersonality.analytical:
        return l10n.profileKiboPersonalityAnalytical;
      case KiboCommunicationPersonality.energetic:
        return l10n.profileKiboPersonalityEnergetic;
      case KiboCommunicationPersonality.supportive:
        return l10n.profileKiboPersonalitySupportive;
    }
  }
}

/// Immutable user preferences governing Kibo's interaction behavior.
@immutable
class KiboPreferences {
  const KiboPreferences({
    this.interactionFrequency = KiboInteractionFrequency.balanced,
    this.personality = KiboCommunicationPersonality.friendly,
    this.proactiveReactionsEnabled = true,
  });

  final KiboInteractionFrequency interactionFrequency;
  final KiboCommunicationPersonality personality;
  final bool proactiveReactionsEnabled;

  KiboPreferences copyWith({
    KiboInteractionFrequency? interactionFrequency,
    KiboCommunicationPersonality? personality,
    bool? proactiveReactionsEnabled,
  }) {
    return KiboPreferences(
      interactionFrequency: interactionFrequency ?? this.interactionFrequency,
      personality: personality ?? this.personality,
      proactiveReactionsEnabled:
          proactiveReactionsEnabled ?? this.proactiveReactionsEnabled,
    );
  }
}

/// Active screen or feature context for Kibo.
enum KiboCompanionContext {
  home,
  nutrition,
  workout,
  analytics,
  profile,
  aiAssistant,
}

/// Contextual companion reaction triggered by domain events (e.g. nutrition, workout, or analytics).
enum KiboContextualReaction {
  photoAnalysisStarted,
  photoAnalysisCompleted,
  proteinGoalReached,
  overCalorieTarget,
  mealConfirmed,
  workoutStarted,
  workoutSetCompleted,
  workoutCompleted,
  personalRecordAchieved,
  workoutRestingBetweenSets,
  workoutDiscarded,
  analyticsWeightRecorded,
  analyticsWeeklySummaryAvailable,
  analyticsWorkoutConsistencyImproved,
  analyticsNutritionLoggingIncomplete,
  analyticsCalorieRecommendationAvailable,
  analyticsInsufficientEnergyEvidence,
}

/// Interactive user action presented inside Kibo's expandable companion panel.
@immutable
class KiboUserAction {
  const KiboUserAction({
    required this.id,
    required this.label,
    required this.targetAnimationState,
    required this.targetExpression,
  });

  final String id;
  final String label;
  final KiboAnimationState targetAnimationState;
  final KiboFacialExpression targetExpression;
}

/// Immutable state representing Kibo's current presentation, context, preferences, and message.
@immutable
class KiboCompanionState {
  const KiboCompanionState({
    required this.animationState,
    required this.expression,
    required this.context,
    required this.isExpanded,
    required this.isBubbleVisible,
    required this.availableActions,
    this.preferences = const KiboPreferences(),
    this.customMessageOverride,
    this.contextualReaction,
  });

  final KiboAnimationState animationState;
  final KiboFacialExpression expression;
  final KiboCompanionContext context;
  final bool isExpanded;
  final bool isBubbleVisible;
  final List<KiboUserAction> availableActions;
  final KiboPreferences preferences;
  final String? customMessageOverride;
  final KiboContextualReaction? contextualReaction;

  String localizedMessage(AppLocalizations l10n) {
    final baseMessage = _resolveBaseMessage(l10n);
    switch (preferences.personality) {
      case KiboCommunicationPersonality.friendly:
        return baseMessage;
      case KiboCommunicationPersonality.analytical:
        return '[${l10n.profileKiboPersonalityAnalytical}] $baseMessage';
      case KiboCommunicationPersonality.energetic:
        return '[${l10n.profileKiboPersonalityEnergetic}] $baseMessage';
      case KiboCommunicationPersonality.supportive:
        return '[${l10n.profileKiboPersonalitySupportive}] $baseMessage';
    }
  }

  String _resolveBaseMessage(AppLocalizations l10n) {
    if (customMessageOverride != null && customMessageOverride!.isNotEmpty) {
      return customMessageOverride!;
    }
    if (contextualReaction != null) {
      switch (contextualReaction!) {
        case KiboContextualReaction.photoAnalysisStarted:
          return l10n.kiboNutritionPhotoAnalyzing;
        case KiboContextualReaction.photoAnalysisCompleted:
          return l10n.kiboNutritionPhotoCompleted;
        case KiboContextualReaction.proteinGoalReached:
          return l10n.kiboNutritionProteinGoalReached;
        case KiboContextualReaction.overCalorieTarget:
          return l10n.kiboNutritionOverCalorieTarget;
        case KiboContextualReaction.mealConfirmed:
          return l10n.kiboNutritionMealConfirmed;
        case KiboContextualReaction.workoutStarted:
          return l10n.kiboWorkoutStarted;
        case KiboContextualReaction.workoutSetCompleted:
          return l10n.kiboWorkoutSetCompleted;
        case KiboContextualReaction.workoutCompleted:
          return l10n.kiboWorkoutCompleted;
        case KiboContextualReaction.personalRecordAchieved:
          return l10n.kiboWorkoutPersonalRecord;
        case KiboContextualReaction.workoutRestingBetweenSets:
          return l10n.kiboWorkoutResting;
        case KiboContextualReaction.workoutDiscarded:
          return l10n.kiboWorkoutDiscarded;
        case KiboContextualReaction.analyticsWeightRecorded:
          return l10n.kiboAnalyticsWeightRecorded;
        case KiboContextualReaction.analyticsWeeklySummaryAvailable:
          return l10n.kiboAnalyticsWeeklySummary;
        case KiboContextualReaction.analyticsWorkoutConsistencyImproved:
          return l10n.kiboAnalyticsWorkoutConsistency;
        case KiboContextualReaction.analyticsNutritionLoggingIncomplete:
          return l10n.kiboAnalyticsNutritionIncomplete;
        case KiboContextualReaction.analyticsCalorieRecommendationAvailable:
          return l10n.kiboAnalyticsRecommendationAvailable;
        case KiboContextualReaction.analyticsInsufficientEnergyEvidence:
          return l10n.kiboAnalyticsInsufficientEvidence;
      }
    }
    switch (context) {
      case KiboCompanionContext.home:
        return l10n.kiboMsgHome;
      case KiboCompanionContext.nutrition:
        return l10n.kiboMsgNutrition;
      case KiboCompanionContext.workout:
        return l10n.kiboMsgWorkout;
      case KiboCompanionContext.analytics:
        return l10n.kiboMsgAnalytics;
      case KiboCompanionContext.profile:
      case KiboCompanionContext.aiAssistant:
        return l10n.kiboMsgProfile;
    }
  }

  KiboCompanionState copyWith({
    KiboAnimationState? animationState,
    KiboFacialExpression? expression,
    KiboCompanionContext? context,
    bool? isExpanded,
    bool? isBubbleVisible,
    List<KiboUserAction>? availableActions,
    KiboPreferences? preferences,
    String? customMessageOverride,
    KiboContextualReaction? contextualReaction,
  }) {
    return KiboCompanionState(
      animationState: animationState ?? this.animationState,
      expression: expression ?? this.expression,
      context: context ?? this.context,
      isExpanded: isExpanded ?? this.isExpanded,
      isBubbleVisible: isBubbleVisible ?? this.isBubbleVisible,
      availableActions: availableActions ?? this.availableActions,
      preferences: preferences ?? this.preferences,
      customMessageOverride: customMessageOverride,
      contextualReaction: contextualReaction,
    );
  }
}
