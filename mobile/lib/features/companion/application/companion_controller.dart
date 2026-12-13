import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/companion_models.dart';

/// Pure companion interaction policy mapping application contexts to Kibo states.
abstract final class KiboCompanionPolicy {
  static const List<KiboUserAction> defaultActions = [
    KiboUserAction(
      id: 'state_idle',
      label: 'Idle',
      targetAnimationState: KiboAnimationState.idle,
      targetExpression: KiboFacialExpression.neutral,
    ),
    KiboUserAction(
      id: 'state_happy',
      label: 'Happy',
      targetAnimationState: KiboAnimationState.happy,
      targetExpression: KiboFacialExpression.cheerful,
    ),
    KiboUserAction(
      id: 'state_thinking',
      label: 'Thinking',
      targetAnimationState: KiboAnimationState.thinking,
      targetExpression: KiboFacialExpression.curious,
    ),
    KiboUserAction(
      id: 'state_workout',
      label: 'Workout',
      targetAnimationState: KiboAnimationState.workout,
      targetExpression: KiboFacialExpression.focused,
    ),
    KiboUserAction(
      id: 'state_resting',
      label: 'Resting',
      targetAnimationState: KiboAnimationState.resting,
      targetExpression: KiboFacialExpression.calm,
    ),
    KiboUserAction(
      id: 'state_encouraging',
      label: 'Encouraging',
      targetAnimationState: KiboAnimationState.encouraging,
      targetExpression: KiboFacialExpression.motivating,
    ),
  ];

  static (KiboAnimationState, KiboFacialExpression) stateForContext(
    KiboCompanionContext context,
  ) {
    switch (context) {
      case KiboCompanionContext.home:
        return (KiboAnimationState.encouraging, KiboFacialExpression.motivating);
      case KiboCompanionContext.nutrition:
        return (KiboAnimationState.happy, KiboFacialExpression.cheerful);
      case KiboCompanionContext.workout:
        return (KiboAnimationState.workout, KiboFacialExpression.focused);
      case KiboCompanionContext.analytics:
        return (KiboAnimationState.thinking, KiboFacialExpression.curious);
      case KiboCompanionContext.profile:
        return (KiboAnimationState.resting, KiboFacialExpression.calm);
      case KiboCompanionContext.aiAssistant:
        return (KiboAnimationState.thinking, KiboFacialExpression.curious);
    }
  }

  static KiboCompanionState initialState() {
    final (anim, expr) = stateForContext(KiboCompanionContext.home);
    return KiboCompanionState(
      animationState: anim,
      expression: expr,
      context: KiboCompanionContext.home,
      isExpanded: false,
      isBubbleVisible: true,
      availableActions: defaultActions,
    );
  }
}

/// Riverpod controller managing Kibo's state across the five primary screens.
class KiboCompanionController extends StateNotifier<KiboCompanionState> {
  KiboCompanionController() : super(KiboCompanionPolicy.initialState());

  void syncWithContext(KiboCompanionContext context) {
    if (state.context == context) {
      return;
    }
    final (anim, expr) = KiboCompanionPolicy.stateForContext(context);
    state = state.copyWith(
      context: context,
      animationState: anim,
      expression: expr,
      customMessageOverride: null,
    );
  }

  void triggerAction(KiboUserAction action) {
    state = state.copyWith(
      animationState: action.targetAnimationState,
      expression: action.targetExpression,
    );
  }

  void setAnimationState(KiboAnimationState animationState) {
    final matchingAction = KiboCompanionPolicy.defaultActions.firstWhere(
      (a) => a.targetAnimationState == animationState,
      orElse: () => KiboCompanionPolicy.defaultActions.first,
    );
    triggerAction(matchingAction);
  }

  /// Sets Kibo's state and expression in response to a domain interaction (such as nutrition logging).
  ///
  /// Respects user-configured [KiboPreferences]:
  /// - When `proactiveReactionsEnabled` is `false`, domain events do not trigger
  ///   proactive companion reactions.
  /// - When `interactionFrequency` is [KiboInteractionFrequency.minimal], minor
  ///   transient events are suppressed while major milestones still update state
  ///   without forcing the speech bubble open.
  void triggerContextualReaction(KiboContextualReaction reaction) {
    if (!state.preferences.proactiveReactionsEnabled) {
      return;
    }

    final isMinorTransientEvent = switch (reaction) {
      KiboContextualReaction.photoAnalysisStarted ||
      KiboContextualReaction.workoutRestingBetweenSets ||
      KiboContextualReaction.analyticsNutritionLoggingIncomplete =>
        true,
      _ => false,
    };

    if (state.preferences.interactionFrequency ==
            KiboInteractionFrequency.minimal &&
        isMinorTransientEvent) {
      return;
    }

    final (anim, expr) = switch (reaction) {
      KiboContextualReaction.photoAnalysisStarted => (
        KiboAnimationState.thinking,
        KiboFacialExpression.focused,
      ),
      KiboContextualReaction.photoAnalysisCompleted => (
        KiboAnimationState.thinking,
        KiboFacialExpression.curious,
      ),
      KiboContextualReaction.proteinGoalReached => (
        KiboAnimationState.happy,
        KiboFacialExpression.cheerful,
      ),
      KiboContextualReaction.overCalorieTarget => (
        KiboAnimationState.thinking,
        KiboFacialExpression.motivating,
      ),
      KiboContextualReaction.mealConfirmed => (
        KiboAnimationState.happy,
        KiboFacialExpression.cheerful,
      ),
      KiboContextualReaction.workoutStarted => (
        KiboAnimationState.workout,
        KiboFacialExpression.focused,
      ),
      KiboContextualReaction.workoutSetCompleted => (
        KiboAnimationState.encouraging,
        KiboFacialExpression.motivating,
      ),
      KiboContextualReaction.workoutCompleted => (
        KiboAnimationState.happy,
        KiboFacialExpression.cheerful,
      ),
      KiboContextualReaction.personalRecordAchieved => (
        KiboAnimationState.happy,
        KiboFacialExpression.cheerful,
      ),
      KiboContextualReaction.workoutRestingBetweenSets => (
        KiboAnimationState.resting,
        KiboFacialExpression.calm,
      ),
      KiboContextualReaction.workoutDiscarded => (
        KiboAnimationState.encouraging,
        KiboFacialExpression.calm,
      ),
      KiboContextualReaction.analyticsWeightRecorded => (
        KiboAnimationState.happy,
        KiboFacialExpression.cheerful,
      ),
      KiboContextualReaction.analyticsWeeklySummaryAvailable => (
        KiboAnimationState.thinking,
        KiboFacialExpression.curious,
      ),
      KiboContextualReaction.analyticsWorkoutConsistencyImproved => (
        KiboAnimationState.encouraging,
        KiboFacialExpression.motivating,
      ),
      KiboContextualReaction.analyticsNutritionLoggingIncomplete => (
        KiboAnimationState.thinking,
        KiboFacialExpression.calm,
      ),
      KiboContextualReaction.analyticsCalorieRecommendationAvailable => (
        KiboAnimationState.thinking,
        KiboFacialExpression.curious,
      ),
      KiboContextualReaction.analyticsInsufficientEnergyEvidence => (
        KiboAnimationState.encouraging,
        KiboFacialExpression.calm,
      ),
    };

    final shouldShowBubble = state.preferences.interactionFrequency !=
            KiboInteractionFrequency.minimal
        ? true
        : state.isBubbleVisible;

    state = state.copyWith(
      animationState: anim,
      expression: expr,
      isBubbleVisible: shouldShowBubble,
      contextualReaction: reaction,
      customMessageOverride: null,
    );
  }

  /// Updates Kibo's interaction preferences and adjusts expression/visibility accordingly.
  void updatePreferences(KiboPreferences preferences) {
    final nextExpression = switch (preferences.personality) {
      KiboCommunicationPersonality.friendly => state.expression,
      KiboCommunicationPersonality.analytical => KiboFacialExpression.curious,
      KiboCommunicationPersonality.energetic => KiboFacialExpression.motivating,
      KiboCommunicationPersonality.supportive => KiboFacialExpression.calm,
    };

    final nextBubbleVisible =
        preferences.interactionFrequency == KiboInteractionFrequency.active
            ? true
            : state.isBubbleVisible;

    state = state.copyWith(
      preferences: preferences,
      expression: nextExpression,
      isBubbleVisible: nextBubbleVisible,
      contextualReaction: state.contextualReaction,
      customMessageOverride: state.customMessageOverride,
    );
  }

  void toggleExpanded() {
    state = state.copyWith(
      isExpanded: !state.isExpanded,
      contextualReaction: state.contextualReaction,
      customMessageOverride: state.customMessageOverride,
    );
  }

  void toggleBubbleVisibility() {
    state = state.copyWith(
      isBubbleVisible: !state.isBubbleVisible,
      contextualReaction: state.contextualReaction,
      customMessageOverride: state.customMessageOverride,
    );
  }
}

/// Global provider for Kibo's companion state.
final kiboCompanionProvider =
    StateNotifierProvider<KiboCompanionController, KiboCompanionState>(
  (ref) => KiboCompanionController(),
);
