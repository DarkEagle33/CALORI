import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../application/profile_settings_controller.dart';
import '../domain/profile_settings_models.dart';

/// Bottom sheet for editing fitness goals, target weight, goal pace, target date,
/// activity level, and energy estimation preferences.
///
/// Updates shared onboarding state and propagates to Analytics without
/// automatically modifying confirmed calorie targets.
class GoalsEditSheet extends ConsumerStatefulWidget {
  const GoalsEditSheet({super.key});

  @override
  ConsumerState<GoalsEditSheet> createState() => _GoalsEditSheetState();
}

class _GoalsEditSheetState extends ConsumerState<GoalsEditSheet> {
  late FitnessGoalType _primaryGoal;
  late GoalPace _preferredPace;
  late ActivityLevel _activityLevel;
  late EnergyEstimationMethod _energyMethod;
  BiologicalSex? _biologicalSex;
  late final TextEditingController _targetWeightController;
  late final TextEditingController _targetDateController;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final record = ref.read(onboardingControllerProvider).completedRecord;
    final unitSystem = ref.read(profileSettingsControllerProvider).unitSystem;
    final goals = record?.fitnessGoalPreferences;

    _primaryGoal = goals?.primaryGoal ?? FitnessGoalType.loseWeight;
    _preferredPace = goals?.preferredPace ?? GoalPace.steady;
    _activityLevel = record?.activityLevel ?? ActivityLevel.moderatelyActive;
    _energyMethod =
        record?.userProfile.energyEstimationMethod ??
        EnergyEstimationMethod.weightBased;
    _biologicalSex = record?.userProfile.biologicalSex ?? BiologicalSex.male;

    _targetWeightController = TextEditingController(
      text: goals?.targetWeightKg != null
          ? UnitConverter.weightInputString(goals!.targetWeightKg!, unitSystem)
          : '',
    );
    _targetDateController = TextEditingController(
      text: goals?.targetDateIso ?? '',
    );
  }

  @override
  void dispose() {
    _targetWeightController.dispose();
    _targetDateController.dispose();
    super.dispose();
  }

  Future<void> _save(
    AppLocalizations l10n,
    MeasurementUnitSystem unitSystem,
  ) async {
    final rawTargetWeight = _targetWeightController.text.trim();
    final canonicalTargetKg = UnitConverter.parseWeightInputToCanonicalKg(
      rawTargetWeight,
      unitSystem,
    );

    if (_primaryGoal.requiresTargetWeight &&
        (canonicalTargetKg == null ||
            !OnboardingInputValidator.isValidWeightKg(
              canonicalTargetKg.toString(),
            ))) {
      setState(() => _errorMessage = l10n.onboardingErrorTargetWeight);
      return;
    }

    if (rawTargetWeight.isNotEmpty &&
        (canonicalTargetKg == null ||
            !OnboardingInputValidator.isValidWeightKg(
              canonicalTargetKg.toString(),
            ))) {
      setState(() => _errorMessage = l10n.onboardingErrorWeight);
      return;
    }

    final rawDate = _targetDateController.text.trim();
    if (!OnboardingInputValidator.isValidOptionalFutureDateIso(rawDate)) {
      setState(() => _errorMessage = l10n.onboardingErrorTargetDate);
      return;
    }

    if (_energyMethod.requiresBiologicalSex && _biologicalSex == null) {
      setState(() => _errorMessage = l10n.onboardingErrorSexRequired);
      return;
    }

    final updated = await ref
        .read(onboardingControllerProvider.notifier)
        .updateCompletedGoals(
          primaryGoal: _primaryGoal,
          preferredPace: _preferredPace,
          activityLevel: _activityLevel,
          targetWeightKg: canonicalTargetKg,
          targetDateIso: rawDate.isEmpty ? null : rawDate,
          energyEstimationMethod: _energyMethod,
          biologicalSex:
              _energyMethod.requiresBiologicalSex ? _biologicalSex : null,
        );

    if (updated != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final unitSystem = ref.watch(profileSettingsControllerProvider).unitSystem;
    final weightUnitSuffix =
        unitSystem == MeasurementUnitSystem.metric ? 'kg' : 'lb';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.profileEditGoalsAction,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                l10n.profileGoalTargetChangeNotice,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              l10n.profileLabelGoal,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final goal in FitnessGoalType.values)
                  ChoiceChip(
                    key: ValueKey('profile_goal_${goal.storageKey}'),
                    label: Text(goal.localizedTitle(l10n)),
                    selected: _primaryGoal == goal,
                    onSelected: (_) => setState(() => _primaryGoal = goal),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('profile_goal_target_weight_field'),
                    controller: _targetWeightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelTargetWeight} ($weightUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('profile_goal_target_date_field'),
                    controller: _targetDateController,
                    decoration: InputDecoration(
                      labelText: l10n.onboardingTargetDateLabel,
                      hintText: '2026-09-01',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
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
                    key: ValueKey('profile_pace_${pace.storageKey}'),
                    label: Text(pace.localizedTitle(l10n)),
                    selected: _preferredPace == pace,
                    onSelected: (_) => setState(() => _preferredPace = pace),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              l10n.profileLabelActivity,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final level in ActivityLevel.values)
                  ChoiceChip(
                    key: ValueKey('profile_activity_${level.storageKey}'),
                    label: Text(level.localizedTitle(l10n)),
                    selected: _activityLevel == level,
                    onSelected: (_) => setState(() => _activityLevel = level),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              l10n.onboardingEnergyMethodLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('profile_goal_method_weight'),
                  label: Text(l10n.onboardingMethodWeightBased),
                  selected: _energyMethod == EnergyEstimationMethod.weightBased,
                  onSelected: (_) {
                    setState(() {
                      _energyMethod = EnergyEstimationMethod.weightBased;
                      _biologicalSex ??= BiologicalSex.male;
                    });
                  },
                ),
                ChoiceChip(
                  key: const Key('profile_goal_method_lean_mass'),
                  label: Text(l10n.onboardingMethodLeanMass),
                  selected:
                      _energyMethod == EnergyEstimationMethod.leanMassBased,
                  onSelected: (_) {
                    setState(() {
                      _energyMethod = EnergyEstimationMethod.leanMassBased;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('profile_goals_save_button'),
              onPressed: () => _save(l10n, unitSystem),
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.nutritionSaveChangesAction),
            ),
          ],
        ),
      ),
    );
  }
}
