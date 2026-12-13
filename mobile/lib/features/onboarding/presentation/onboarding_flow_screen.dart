import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../../companion/domain/companion_models.dart';
import '../../companion/presentation/kibo_character_avatar.dart';
import '../../auth/application/auth_controller.dart';
import '../application/onboarding_controller.dart';
import '../domain/onboarding_models.dart';

/// Multi-step onboarding flow (Steps 1–6) with metric validation, optional field
/// preservation, summary editing, and restrained Kibo companion guidance.
class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  ConsumerState<OnboardingFlowScreen> createState() =>
      _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  String? _validationError;

  void _clearError() {
    if (_validationError != null) {
      setState(() {
        _validationError = null;
      });
    }
  }

  void _handleContinue(AppLocalizations l10n) {
    final draft = ref.read(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);

    final error = _validateStepMessage(draft, l10n);
    if (error != null) {
      setState(() {
        _validationError = error;
      });
      return;
    }

    setState(() {
      _validationError = null;
    });
    controller.advanceToNextStepIfValid();
  }

  Future<void> _handleComplete(AppLocalizations l10n) async {
    final draft = ref.read(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);

    if (draft.isSubmitting) return;

    if (!draft.confirmedPersonalizationNotice) {
      setState(() {
        _validationError = l10n.onboardingErrorConfirmRequired;
      });
      return;
    }

    final record = await controller.completeOnboarding();
    if (!mounted) return;
    if (record != null) {
      setState(() {
        _validationError = null;
      });
      final routes = AppRouter.routes;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pushNamedAndRemoveUntil(
          AppRouter.initialRoute,
          (route) => false,
        );
      } else if (routes.containsKey(AppRouter.shellRoute)) {
        // If mounted at '/' inside AuthEntryGateScreen, Riverpod already rebuilds
        // to AppShellScreen; if mounted standalone in a widget test with a '/shell'
        // route override, navigate cleanly when not under AuthEntryGateScreen.
        final gateAncestor =
            context.findAncestorWidgetOfExactType<AuthEntryGateScreen>();
        if (gateAncestor == null) {
          navigator.pushReplacementNamed(AppRouter.shellRoute);
        }
      }
    } else {
      final latestDraft = ref.read(onboardingControllerProvider);
      if (latestDraft.submissionError != null) {
        setState(() {
          _validationError = latestDraft.submissionError;
        });
      }
    }
  }

  String? _validateStepMessage(
    OnboardingDraftState draft,
    AppLocalizations l10n,
  ) {
    switch (draft.currentStep) {
      case OnboardingStep.personalInfo:
        if (!OnboardingInputValidator.isValidDisplayName(draft.displayName)) {
          return l10n.onboardingErrorName;
        }
        if (!OnboardingInputValidator.isValidBirthYear(draft.birthYearInput)) {
          return l10n.onboardingErrorBirthYear;
        }
        if (!OnboardingInputValidator.isValidHeightCm(draft.heightCmInput)) {
          return l10n.onboardingErrorHeight;
        }
        if (draft.energyEstimationMethod.requiresBiologicalSex &&
            draft.biologicalSex == null) {
          return l10n.onboardingErrorSexRequired;
        }
        return null;
      case OnboardingStep.bodyMeasurements:
        if (!OnboardingInputValidator.isValidWeightKg(
          draft.currentWeightKgInput,
        )) {
          return l10n.onboardingErrorWeight;
        }
        if (!OnboardingInputValidator.isValidOptionalRange(
          draft.waistCmInput,
          min: 40.0,
          max: 200.0,
        )) {
          return l10n.onboardingErrorOptionalWaist;
        }
        if (!OnboardingInputValidator.isValidOptionalRange(
          draft.hipCmInput,
          min: 50.0,
          max: 220.0,
        )) {
          return l10n.onboardingErrorOptionalHip;
        }
        if (!OnboardingInputValidator.isValidOptionalRange(
          draft.neckCmInput,
          min: 20.0,
          max: 70.0,
        )) {
          return l10n.onboardingErrorOptionalNeck;
        }
        if (!OnboardingInputValidator.isValidOptionalRange(
          draft.bodyFatPercentageInput,
          min: 3.0,
          max: 65.0,
        )) {
          return l10n.onboardingErrorOptionalBodyFat;
        }
        return null;
      case OnboardingStep.fitnessGoals:
        if (draft.primaryGoal == null) {
          return l10n.onboardingErrorGoalRequired;
        }
        return null;
      case OnboardingStep.activityLevel:
        if (!OnboardingInputValidator.areOtherSportsValid(draft.otherSports)) {
          return l10n.onboardingErrorOtherSportsInvalid;
        }
        return null;
      case OnboardingStep.goalPreferences:
        final requiresTarget = draft.primaryGoal?.requiresTargetWeight ?? false;
        final targetValid = requiresTarget
            ? OnboardingInputValidator.isValidWeightKg(
                draft.targetWeightKgInput,
              )
            : OnboardingInputValidator.isValidOptionalRange(
                draft.targetWeightKgInput,
                min: 30.0,
                max: 300.0,
              );
        if (!targetValid) {
          return l10n.onboardingErrorTargetWeight;
        }
        if (!OnboardingInputValidator.isValidOptionalFutureDateIso(
          draft.targetDateIsoInput,
        )) {
          return l10n.onboardingErrorTargetDate;
        }
        return null;
      case OnboardingStep.summary:
        if (!draft.confirmedPersonalizationNotice) {
          return l10n.onboardingErrorConfirmRequired;
        }
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final draft = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);

    final progress =
        (draft.currentStep.index + 1) / OnboardingStep.values.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.onboardingAppBarTitle),
        actions: [
          IconButton(
            key: const Key('onboarding_sign_out_button'),
            icon: const Icon(Icons.logout),
            tooltip: l10n.profileSignOutAction,
            onPressed: () async {
              await ref.read(onboardingControllerProvider.notifier).clearOnboardingState();
              await ref.read(authControllerProvider.notifier).signOut();
              if (context.mounted && Navigator.of(context).canPop()) {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRouter.initialRoute,
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(colorScheme.primary),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Restrained Kibo companion header
                  _OnboardingKiboHeader(
                    step: draft.currentStep,
                    l10n: l10n,
                  ),
                  const SizedBox(height: 12),

                  _buildCurrentStepCard(context, draft, controller, l10n),
                ],
              ),
            ),
            if (_validationError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                child: Container(
                  key: const Key('onboarding_validation_error_banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _validationError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.dividerColor, width: 1),
                ),
              ),
              child: Row(
                children: [
                  if (draft.currentStep != OnboardingStep.personalInfo) ...[
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('onboarding_back_button'),
                        onPressed: () {
                          setState(() {
                            _validationError = null;
                          });
                          controller.previousStep();
                        },
                        child: Text(l10n.onboardingBackAction),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: draft.currentStep == OnboardingStep.summary
                        ? FilledButton.icon(
                            key: const Key('onboarding_complete_button'),
                            onPressed: draft.isSubmitting
                                ? null
                                : () => _handleComplete(l10n),
                            icon: draft.isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_circle_outline_rounded),
                            label: Text(
                              draft.isSubmitting
                                  ? (l10n.localeName == 'tr'
                                      ? 'Kaydediliyor...'
                                      : 'Saving...')
                                  : l10n.onboardingCompleteAction,
                            ),
                          )
                        : FilledButton(
                            key: const Key('onboarding_continue_button'),
                            onPressed: () => _handleContinue(l10n),
                            child: Text(l10n.onboardingNextAction),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStepCard(
    BuildContext context,
    OnboardingDraftState draft,
    OnboardingController controller,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    switch (draft.currentStep) {
      case OnboardingStep.personalInfo:
        return PremiumSectionCard(
          leadingIcon: Icons.badge_outlined,
          title: l10n.onboardingStep1Title,
          subtitle: l10n.welcomePersonalizationNotice,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                key: const Key('onboarding_name_field'),
                initialValue: draft.displayName,
                decoration: InputDecoration(
                  labelText: l10n.onboardingDisplayNameLabel,
                ),
                onChanged: (value) =>
                    controller.updatePersonalInfo(displayName: value),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('onboarding_birth_year_field'),
                      initialValue: draft.birthYearInput,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.onboardingBirthYearLabel,
                      ),
                      onChanged: (value) =>
                          controller.updatePersonalInfo(birthYearInput: value),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('onboarding_height_cm_field'),
                      initialValue: draft.heightCmInput,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.onboardingHeightCmLabel,
                      ),
                      onChanged: (value) {
                        _clearError();
                        controller.updatePersonalInfo(heightCmInput: value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                l10n.onboardingEnergyMethodLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _SelectableOptionTile(
                optionKey: const Key('onboarding_method_weight_based'),
                title: l10n.onboardingMethodWeightBased,
                isSelected: draft.energyEstimationMethod ==
                    EnergyEstimationMethod.weightBased,
                onTap: () => controller.updatePersonalInfo(
                  energyEstimationMethod: EnergyEstimationMethod.weightBased,
                ),
              ),
              const SizedBox(height: 8),
              _SelectableOptionTile(
                optionKey: const Key('onboarding_method_lean_mass'),
                title: l10n.onboardingMethodLeanMass,
                isSelected: draft.energyEstimationMethod ==
                    EnergyEstimationMethod.leanMassBased,
                onTap: () => controller.updatePersonalInfo(
                  energyEstimationMethod: EnergyEstimationMethod.leanMassBased,
                ),
              ),
              if (draft.energyEstimationMethod.requiresBiologicalSex) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.onboardingSexExplanation,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    ChoiceChip(
                      key: const Key('onboarding_sex_female'),
                      label: Text(l10n.onboardingSexFemale),
                      selected: draft.biologicalSex == BiologicalSex.female,
                      onSelected: (_) => controller.updatePersonalInfo(
                        biologicalSex: BiologicalSex.female,
                      ),
                    ),
                    ChoiceChip(
                      key: const Key('onboarding_sex_male'),
                      label: Text(l10n.onboardingSexMale),
                      selected: draft.biologicalSex == BiologicalSex.male,
                      onSelected: (_) => controller.updatePersonalInfo(
                        biologicalSex: BiologicalSex.male,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );

      case OnboardingStep.bodyMeasurements:
        return PremiumSectionCard(
          leadingIcon: Icons.monitor_weight_outlined,
          title: l10n.onboardingStep2Title,
          child: Column(
            children: [
              TextFormField(
                key: const Key('onboarding_weight_kg_field'),
                initialValue: draft.currentWeightKgInput,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.onboardingWeightKgLabel,
                ),
                onChanged: (value) => controller.updateBodyMeasurements(
                  currentWeightKgInput: value,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('onboarding_waist_cm_field'),
                initialValue: draft.waistCmInput,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.onboardingWaistCmLabel,
                ),
                onChanged: (value) => controller.updateBodyMeasurements(
                  waistCmInput: value,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('onboarding_hip_cm_field'),
                      initialValue: draft.hipCmInput,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.onboardingHipCmLabel,
                      ),
                      onChanged: (value) => controller.updateBodyMeasurements(
                        hipCmInput: value,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('onboarding_neck_cm_field'),
                      initialValue: draft.neckCmInput,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.onboardingNeckCmLabel,
                      ),
                      onChanged: (value) => controller.updateBodyMeasurements(
                        neckCmInput: value,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('onboarding_body_fat_field'),
                initialValue: draft.bodyFatPercentageInput,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.onboardingBodyFatPctLabel,
                ),
                onChanged: (value) => controller.updateBodyMeasurements(
                  bodyFatPercentageInput: value,
                ),
              ),
            ],
          ),
        );

      case OnboardingStep.fitnessGoals:
        return PremiumSectionCard(
          leadingIcon: Icons.flag_outlined,
          title: l10n.onboardingStep3Title,
          child: Column(
            children: [
              for (final goal in FitnessGoalType.values) ...[
                _SelectableOptionTile(
                  optionKey: ValueKey('onboarding_goal_${goal.storageKey}'),
                  title: goal.localizedTitle(l10n),
                  isSelected: draft.primaryGoal == goal,
                  onTap: () => controller.selectPrimaryGoal(goal),
                ),
                if (goal != FitnessGoalType.values.last)
                  const SizedBox(height: 8),
              ],
            ],
          ),
        );

      case OnboardingStep.activityLevel:
        return PremiumSectionCard(
          leadingIcon: Icons.directions_run_rounded,
          title: l10n.onboardingStep4Title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Daily Lifestyle (Non-Exercise)
              Text(
                l10n.onboardingLifestyleSectionTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final lifestyle in LifestyleActivityLevel.values)
                    ChoiceChip(
                      key: ValueKey(
                          'onboarding_lifestyle_${lifestyle.storageKey}'),
                      label: Text(lifestyle.localizedTitle(l10n)),
                      selected: draft.lifestyleActivityLevel == lifestyle,
                      onSelected: (_) =>
                          controller.selectLifestyleActivityLevel(lifestyle),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Sports Experience Level
              Text(
                l10n.onboardingSportsExperienceSectionTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final exp in SportsExperienceLevel.values)
                    ChoiceChip(
                      key: ValueKey('onboarding_experience_${exp.storageKey}'),
                      label: Text(exp.localizedTitle(l10n)),
                      selected: draft.sportsExperienceLevel == exp,
                      onSelected: (_) =>
                          controller.selectSportsExperienceLevel(exp),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 16),

              // Structured Weekly Activity Cards
              Text(
                l10n.onboardingStructuredActivitySectionTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),

              // 1. Resistance / Weight Training Card (0-7 days, 15-240 min)
              _AdaptiveActivityCounterCard(
                cardKey: const Key('onboarding_resistance_card'),
                icon: Icons.fitness_center_rounded,
                title: l10n.onboardingResistanceCardTitle,
                frequencyLabel: l10n.onboardingResistanceFrequencyLabel,
                frequencyValue: draft.resistanceDaysPerWeek,
                minFrequency: 0,
                maxFrequency: 7,
                frequencyDecKey:
                    const Key('onboarding_resistance_days_decrement'),
                frequencyValueKey:
                    const Key('onboarding_resistance_days_value'),
                frequencyIncKey:
                    const Key('onboarding_resistance_days_increment'),
                onFrequencyChanged: controller.setResistanceDaysPerWeek,
                durationSectionKey:
                    const Key('onboarding_resistance_minutes_section'),
                durationLabel: l10n.onboardingResistanceDurationLabel,
                durationValue: draft.resistanceMinutesPerSession,
                minDuration: 15,
                maxDuration: 240,
                durationStep: 5,
                durationDecKey:
                    const Key('onboarding_resistance_minutes_decrement'),
                durationValueKey:
                    const Key('onboarding_resistance_minutes_value'),
                durationIncKey:
                    const Key('onboarding_resistance_minutes_increment'),
                onDurationChanged: controller.setResistanceMinutesPerSession,
              ),
              const SizedBox(height: 10),

              // 2. Cardio Card (0-14 sessions, 5-240 min)
              _AdaptiveActivityCounterCard(
                cardKey: const Key('onboarding_cardio_card'),
                icon: Icons.monitor_heart_outlined,
                title: l10n.onboardingCardioCardTitle,
                frequencyLabel: l10n.onboardingCardioFrequencyLabel,
                frequencyValue: draft.cardioSessionsPerWeek,
                minFrequency: 0,
                maxFrequency: 14,
                frequencyDecKey:
                    const Key('onboarding_cardio_sessions_decrement'),
                frequencyValueKey:
                    const Key('onboarding_cardio_sessions_value'),
                frequencyIncKey:
                    const Key('onboarding_cardio_sessions_increment'),
                onFrequencyChanged: controller.setCardioSessionsPerWeek,
                durationSectionKey:
                    const Key('onboarding_cardio_minutes_section'),
                durationLabel: l10n.onboardingCardioDurationLabel,
                durationValue: draft.cardioMinutesPerSession,
                minDuration: 5,
                maxDuration: 240,
                durationStep: 5,
                durationDecKey:
                    const Key('onboarding_cardio_minutes_decrement'),
                durationValueKey:
                    const Key('onboarding_cardio_minutes_value'),
                durationIncKey:
                    const Key('onboarding_cardio_minutes_increment'),
                onDurationChanged: controller.setCardioMinutesPerSession,
              ),
              const SizedBox(height: 10),

              // 3. Walking Card (0-7 days, 5-240 min per walking day)
              _AdaptiveActivityCounterCard(
                cardKey: const Key('onboarding_walking_card'),
                icon: Icons.directions_walk_rounded,
                title: l10n.onboardingWalkingCardTitle,
                frequencyLabel: l10n.onboardingWalkingFrequencyLabel,
                frequencyValue: draft.walkingDaysPerWeek,
                minFrequency: 0,
                maxFrequency: 7,
                frequencyDecKey:
                    const Key('onboarding_walking_days_decrement'),
                frequencyValueKey:
                    const Key('onboarding_walking_days_value'),
                frequencyIncKey:
                    const Key('onboarding_walking_days_increment'),
                onFrequencyChanged: controller.setWalkingDaysPerWeek,
                durationSectionKey:
                    const Key('onboarding_walking_minutes_section'),
                durationLabel: l10n.onboardingWalkingDurationLabel,
                durationValue: draft.walkingMinutesPerWalkingDay,
                minDuration: 5,
                maxDuration: 240,
                durationStep: 5,
                durationDecKey:
                    const Key('onboarding_walking_minutes_decrement'),
                durationValueKey:
                    const Key('onboarding_walking_minutes_value'),
                durationIncKey:
                    const Key('onboarding_walking_minutes_increment'),
                onDurationChanged: controller.setWalkingMinutesPerWalkingDay,
              ),
              const SizedBox(height: 12),

              // 4. Other Sports Card (dynamic list, max 10)
              _OtherSportsSection(
                entries: draft.otherSports,
                controller: controller,
                l10n: l10n,
              ),
            ],
          ),
        );

      case OnboardingStep.goalPreferences:
        final requiresTarget = draft.primaryGoal?.requiresTargetWeight ?? false;
        final isLoseWeight = draft.primaryGoal == FitnessGoalType.loseWeight;
        return PremiumSectionCard(
          leadingIcon: Icons.tune_rounded,
          title: l10n.onboardingStep5Title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isLoseWeight) ...[
                Text(
                  l10n.onboardingWeightLossStrategyLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final strategy in WeightLossStrategy.values) ...[
                  _SelectableOptionTile(
                    optionKey: ValueKey(
                        'onboarding_strategy_${strategy.storageKey}'),
                    title: strategy.localizedTitle(l10n),
                    subtitle: strategy.localizedDescription(l10n),
                    isSelected: draft.weightLossStrategy == strategy,
                    onTap: () => controller.selectWeightLossStrategy(strategy),
                  ),
                  if (strategy != WeightLossStrategy.values.last)
                    const SizedBox(height: 8),
                ],
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const Key('onboarding_target_weight_field'),
                initialValue: draft.targetWeightKgInput,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: requiresTarget
                      ? l10n.onboardingTargetWeightKgLabel
                      : l10n.onboardingTargetWeightOptionalLabel,
                ),
                onChanged: (value) => controller.updateGoalPreferences(
                  targetWeightKgInput: value,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.onboardingPaceLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pace in GoalPace.values)
                    ChoiceChip(
                      key: ValueKey('onboarding_pace_${pace.storageKey}'),
                      label: Text(pace.localizedTitle(l10n)),
                      selected: draft.preferredPace == pace,
                      onSelected: (_) => controller.updateGoalPreferences(
                        preferredPace: pace,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('onboarding_target_date_field'),
                initialValue: draft.targetDateIsoInput,
                decoration: InputDecoration(
                  labelText: l10n.onboardingTargetDateLabel,
                ),
                onChanged: (value) => controller.updateGoalPreferences(
                  targetDateIsoInput: value,
                ),
              ),
            ],
          ),
        );

      case OnboardingStep.summary:
        final notProvided = l10n.onboardingNotProvided;
        return PremiumSectionCard(
          leadingIcon: Icons.assignment_turned_in_outlined,
          title: l10n.onboardingStep6Title,
          subtitle: l10n.onboardingSummaryDisclaimer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummarySectionRow(
                title: l10n.onboardingStep1Title,
                details:
                    '${draft.displayName} • ${draft.birthYearInput} • ${draft.heightCmInput} cm',
                editKey: const Key('summary_edit_personal'),
                editLabel: l10n.onboardingEditSectionAction,
                onEdit: () => controller.goToStep(OnboardingStep.personalInfo),
              ),
              const Divider(height: 16),
              _SummarySectionRow(
                title: l10n.onboardingStep2Title,
                details:
                    '${draft.currentWeightKgInput} kg • Waist: ${draft.waistCmInput.trim().isEmpty ? notProvided : "${draft.waistCmInput} cm"}',
                editKey: const Key('summary_edit_measurements'),
                editLabel: l10n.onboardingEditSectionAction,
                onEdit: () =>
                    controller.goToStep(OnboardingStep.bodyMeasurements),
              ),
              const Divider(height: 16),
              _SummarySectionRow(
                title: l10n.onboardingStep3Title,
                details:
                    draft.primaryGoal?.localizedTitle(l10n) ?? notProvided,
                editKey: const Key('summary_edit_goal'),
                editLabel: l10n.onboardingEditSectionAction,
                onEdit: () => controller.goToStep(OnboardingStep.fitnessGoals),
              ),
              const Divider(height: 16),
              _SummarySectionRow(
                title: l10n.onboardingStep4Title,
                details: _formatActivitySummary(draft, l10n),
                editKey: const Key('summary_edit_activity'),
                editLabel: l10n.onboardingEditSectionAction,
                onEdit: () => controller.goToStep(OnboardingStep.activityLevel),
              ),
              const Divider(height: 16),
              _SummarySectionRow(
                title: l10n.onboardingStep5Title,
                details:
                    'Target: ${draft.targetWeightKgInput.trim().isEmpty ? notProvided : "${draft.targetWeightKgInput} kg"} • ${draft.preferredPace.localizedTitle(l10n)}',
                editKey: const Key('summary_edit_preferences'),
                editLabel: l10n.onboardingEditSectionAction,
                onEdit: () =>
                    controller.goToStep(OnboardingStep.goalPreferences),
              ),
              const Divider(height: 18),
              CheckboxListTile(
                key: const Key('onboarding_summary_confirm_checkbox'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: draft.confirmedPersonalizationNotice,
                onChanged: (checked) => controller
                    .setPersonalizationNoticeConfirmed(checked ?? false),
                title: Text(
                  l10n.onboardingSummaryConfirmCheckbox,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }

  static String _formatActivitySummary(
    OnboardingDraftState draft,
    AppLocalizations l10n,
  ) {
    final parts = <String>[
      draft.lifestyleActivityLevel.localizedTitle(l10n),
      draft.sportsExperienceLevel.localizedTitle(l10n),
    ];
    final exercises = <String>[];
    if (draft.resistanceDaysPerWeek > 0) {
      exercises.add('${draft.resistanceDaysPerWeek}x res');
    }
    if (draft.cardioSessionsPerWeek > 0) {
      exercises.add('${draft.cardioSessionsPerWeek}x cardio');
    }
    if (draft.walkingDaysPerWeek > 0) {
      exercises.add('${draft.walkingDaysPerWeek}d walk');
    }
    if (draft.otherSports.isNotEmpty) {
      exercises.add('+${draft.otherSports.length} sports');
    }
    if (exercises.isNotEmpty) {
      parts.add(exercises.join(', '));
    }
    return parts.join(' • ');
  }
}

class _SelectableOptionTile extends StatelessWidget {
  const _SelectableOptionTile({
    required this.optionKey,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.subtitle,
  });

  final Key optionKey;
  final String title;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      key: optionKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.55)
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colorScheme.primary : colorScheme.outline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingKiboHeader extends StatelessWidget {
  const _OnboardingKiboHeader({
    required this.step,
    required this.l10n,
  });

  final OnboardingStep step;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final (anim, expr, msg) = switch (step) {
      OnboardingStep.personalInfo || OnboardingStep.bodyMeasurements => (
          KiboAnimationState.idle,
          KiboFacialExpression.cheerful,
          l10n.kiboOnboardingPersonal,
        ),
      OnboardingStep.fitnessGoals ||
      OnboardingStep.activityLevel ||
      OnboardingStep.goalPreferences =>
        (
          KiboAnimationState.encouraging,
          KiboFacialExpression.motivating,
          l10n.kiboOnboardingGoals,
        ),
      OnboardingStep.summary => (
          KiboAnimationState.happy,
          KiboFacialExpression.cheerful,
          l10n.kiboOnboardingSummary,
        ),
    };

    return Container(
      key: ValueKey('onboarding_kibo_${step.name}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Row(
        children: [
          KiboCharacterSlot(
            animationState: anim,
            expression: expr,
            size: 48,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              msg,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummarySectionRow extends StatelessWidget {
  const _SummarySectionRow({
    required this.title,
    required this.details,
    required this.editKey,
    required this.editLabel,
    required this.onEdit,
  });

  final String title;
  final String details;
  final Key editKey;
  final String editLabel;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                details,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: editKey,
          onPressed: onEdit,
          child: Text(editLabel),
        ),
      ],
    );
  }
}

class _AdaptiveActivityCounterCard extends StatelessWidget {
  const _AdaptiveActivityCounterCard({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.frequencyLabel,
    required this.frequencyValue,
    required this.minFrequency,
    required this.maxFrequency,
    required this.frequencyDecKey,
    required this.frequencyValueKey,
    required this.frequencyIncKey,
    required this.onFrequencyChanged,
    required this.durationSectionKey,
    required this.durationLabel,
    required this.durationValue,
    required this.minDuration,
    required this.maxDuration,
    required this.durationStep,
    required this.durationDecKey,
    required this.durationValueKey,
    required this.durationIncKey,
    required this.onDurationChanged,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String frequencyLabel;
  final int frequencyValue;
  final int minFrequency;
  final int maxFrequency;
  final Key frequencyDecKey;
  final Key frequencyValueKey;
  final Key frequencyIncKey;
  final ValueChanged<int> onFrequencyChanged;

  final Key durationSectionKey;
  final String durationLabel;
  final int durationValue;
  final int minDuration;
  final int maxDuration;
  final int durationStep;
  final Key durationDecKey;
  final Key durationValueKey;
  final Key durationIncKey;
  final ValueChanged<int> onDurationChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isActive = frequencyValue > 0;

    return Container(
      key: cardKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive
            ? colorScheme.primaryContainer.withValues(alpha: 0.25)
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? colorScheme.primary : colorScheme.outline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _StepperControlRow(
            label: frequencyLabel,
            value: frequencyValue,
            min: minFrequency,
            max: maxFrequency,
            step: 1,
            decrementKey: frequencyDecKey,
            valueKey: frequencyValueKey,
            incrementKey: frequencyIncKey,
            onChanged: onFrequencyChanged,
          ),
          if (isActive) ...[
            const SizedBox(height: 8),
            Container(
              key: durationSectionKey,
              padding: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: theme.dividerColor, width: 1),
                ),
              ),
              child: _StepperControlRow(
                label: durationLabel,
                value: durationValue,
                min: minDuration,
                max: maxDuration,
                step: durationStep,
                decrementKey: durationDecKey,
                valueKey: durationValueKey,
                incrementKey: durationIncKey,
                onChanged: onDurationChanged,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepperControlRow extends StatelessWidget {
  const _StepperControlRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.decrementKey,
    required this.valueKey,
    required this.incrementKey,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final Key decrementKey;
  final Key valueKey;
  final Key incrementKey;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canDecrement = value > min;
    final canIncrement = value < max;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall,
          ),
        ),
        Semantics(
          button: true,
          label: '$label -',
          child: SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              key: decrementKey,
              onPressed: canDecrement
                  ? () => onChanged((value - step).clamp(min, max))
                  : null,
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '$value',
            key: valueKey,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: '$label +',
          child: SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              key: incrementKey,
              onPressed: canIncrement
                  ? () => onChanged((value + step).clamp(min, max))
                  : null,
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
          ),
        ),
      ],
    );
  }
}

class _OtherSportsSection extends StatelessWidget {
  const _OtherSportsSection({
    required this.entries,
    required this.controller,
    required this.l10n,
  });

  final List<ActivitySportEntry> entries;
  final OnboardingController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canAddMore = entries.length < StructuredActivityProfile.maxOtherSports;

    return Container(
      key: const Key('onboarding_other_sports_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sports_tennis_rounded,
                  size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.onboardingOtherSportsCardTitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('onboarding_add_other_sport_button'),
                onPressed: canAddMore ? () => controller.addOtherSport() : null,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.onboardingOtherSportsAddAction),
              ),
            ],
          ),
          for (var i = 0; i < entries.length; i++) ...[
            const SizedBox(height: 10),
            _OtherSportEntryTile(
              index: i,
              entry: entries[i],
              controller: controller,
              l10n: l10n,
            ),
          ],
        ],
      ),
    );
  }
}

class _OtherSportEntryTile extends StatelessWidget {
  const _OtherSportEntryTile({
    required this.index,
    required this.entry,
    required this.controller,
    required this.l10n,
  });

  final int index;
  final ActivitySportEntry entry;
  final OnboardingController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: ValueKey('onboarding_other_sport_item_$index'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<SportCode>(
                      key: ValueKey('onboarding_other_sport_code_$index'),
                      value: entry.sportCode,
                      isExpanded: true,
                      items: [
                        for (final code in SportCode.values)
                          DropdownMenuItem(
                            value: code,
                            child: Text(code.localizedTitle(l10n)),
                          ),
                      ],
                      onChanged: (selected) {
                        if (selected != null) {
                          controller.updateOtherSport(
                            index,
                            entry.copyWith(
                              sportCode: selected,
                              customLabel: selected == SportCode.other
                                  ? (entry.customLabel ?? '')
                                  : null,
                              clearCustomLabel: selected != SportCode.other,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: ValueKey('onboarding_other_sport_remove_$index'),
                  onPressed: () => controller.removeOtherSport(index),
                  icon: Icon(Icons.delete_outline_rounded,
                      color: colorScheme.error),
                ),
              ),
            ],
          ),
          if (entry.sportCode == SportCode.other) ...[
            const SizedBox(height: 8),
            TextFormField(
              key: ValueKey('onboarding_other_sport_custom_label_$index'),
              initialValue: entry.customLabel ?? '',
              decoration: InputDecoration(
                labelText: l10n.onboardingOtherSportsCustomLabelField,
              ),
              onChanged: (val) => controller.updateOtherSport(
                index,
                entry.copyWith(customLabel: val),
              ),
            ),
          ],
          const SizedBox(height: 6),
          _StepperControlRow(
            label: l10n.onboardingOtherSportsSessionsLabel,
            value: entry.sessionsPerWeek,
            min: 1,
            max: 14,
            step: 1,
            decrementKey:
                ValueKey('onboarding_other_sport_sessions_dec_$index'),
            valueKey: ValueKey('onboarding_other_sport_sessions_val_$index'),
            incrementKey:
                ValueKey('onboarding_other_sport_sessions_inc_$index'),
            onChanged: (val) => controller.updateOtherSport(
              index,
              entry.copyWith(sessionsPerWeek: val),
            ),
          ),
          _StepperControlRow(
            label: l10n.onboardingOtherSportsMinutesLabel,
            value: entry.minutesPerSession,
            min: 5,
            max: 240,
            step: 5,
            decrementKey:
                ValueKey('onboarding_other_sport_minutes_dec_$index'),
            valueKey: ValueKey('onboarding_other_sport_minutes_val_$index'),
            incrementKey:
                ValueKey('onboarding_other_sport_minutes_inc_$index'),
            onChanged: (val) => controller.updateOtherSport(
              index,
              entry.copyWith(minutesPerSession: val),
            ),
          ),
        ],
      ),
    );
  }
}
