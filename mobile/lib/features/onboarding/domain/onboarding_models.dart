import 'package:flutter/foundation.dart';

import '../../../core/localization/app_localizations.dart';

/// Energy estimation formula selection.
///
/// Biological sex is requested ONLY when [weightBased] is selected because
/// standard weight-based resting energy equations use sex-specific constants.
enum EnergyEstimationMethod {
  weightBased('weight_based', requiresBiologicalSex: true),
  leanMassBased('lean_mass_based', requiresBiologicalSex: false);

  const EnergyEstimationMethod(
    this.storageKey, {
    required this.requiresBiologicalSex,
  });

  final String storageKey;
  final bool requiresBiologicalSex;
}

/// Biological sex used exclusively when required by [EnergyEstimationMethod.weightBased].
enum BiologicalSex {
  female('female'),
  male('male');

  const BiologicalSex(this.storageKey);

  final String storageKey;
}

/// Primary fitness goals available during onboarding Step 3.
enum FitnessGoalType {
  loseWeight('lose_weight', requiresTargetWeight: true),
  maintainWeight('maintain_weight', requiresTargetWeight: false),
  gainWeight('gain_weight', requiresTargetWeight: true),
  buildMuscle('build_muscle', requiresTargetWeight: false),
  improveGeneralFitness('improve_general_fitness', requiresTargetWeight: false);

  const FitnessGoalType(
    this.storageKey, {
    required this.requiresTargetWeight,
  });

  final String storageKey;
  final bool requiresTargetWeight;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case FitnessGoalType.loseWeight:
        return l10n.onboardingGoalLoseWeight;
      case FitnessGoalType.maintainWeight:
        return l10n.onboardingGoalMaintainWeight;
      case FitnessGoalType.gainWeight:
        return l10n.onboardingGoalGainWeight;
      case FitnessGoalType.buildMuscle:
        return l10n.onboardingGoalBuildMuscle;
      case FitnessGoalType.improveGeneralFitness:
        return l10n.onboardingGoalImproveFitness;
    }
  }
}

/// Baseline activity levels available during onboarding Step 4.
enum ActivityLevel {
  sedentary('sedentary'),
  lightlyActive('lightly_active'),
  moderatelyActive('moderately_active'),
  veryActive('very_active'),
  extremelyActive('extremely_active');

  const ActivityLevel(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case ActivityLevel.sedentary:
        return l10n.onboardingActivitySedentary;
      case ActivityLevel.lightlyActive:
        return l10n.onboardingActivityLight;
      case ActivityLevel.moderatelyActive:
        return l10n.onboardingActivityModerate;
      case ActivityLevel.veryActive:
        return l10n.onboardingActivityVery;
      case ActivityLevel.extremelyActive:
        return l10n.onboardingActivityExtreme;
    }
  }

  String localizedDescription(AppLocalizations l10n) {
    switch (this) {
      case ActivityLevel.sedentary:
        return l10n.onboardingActivitySedentaryDesc;
      case ActivityLevel.lightlyActive:
        return l10n.onboardingActivityLightDesc;
      case ActivityLevel.moderatelyActive:
        return l10n.onboardingActivityModerateDesc;
      case ActivityLevel.veryActive:
        return l10n.onboardingActivityVeryDesc;
      case ActivityLevel.extremelyActive:
        return l10n.onboardingActivityExtremeDesc;
    }
  }
}

/// Preferred progression pace for goal preferences (Step 5).
enum GoalPace {
  gradual('gradual'),
  steady('steady'),
  focused('focused');

  const GoalPace(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case GoalPace.gradual:
        return l10n.onboardingPaceGradual;
      case GoalPace.steady:
        return l10n.onboardingPaceSteady;
      case GoalPace.focused:
        return l10n.onboardingPaceFocused;
    }
  }
}

/// Weight-loss strategy preference shown in Step 5 when primaryGoal == loseWeight.
enum WeightLossStrategy {
  standard('standard'),
  musclePreservation('muscle_preservation');

  const WeightLossStrategy(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case WeightLossStrategy.standard:
        return l10n.onboardingWeightLossStrategyStandardTitle;
      case WeightLossStrategy.musclePreservation:
        return l10n.onboardingWeightLossStrategyMusclePreservationTitle;
    }
  }

  String localizedDescription(AppLocalizations l10n) {
    switch (this) {
      case WeightLossStrategy.standard:
        return l10n.onboardingWeightLossStrategyStandardDesc;
      case WeightLossStrategy.musclePreservation:
        return l10n.onboardingWeightLossStrategyMusclePreservationDesc;
    }
  }
}

/// Non-exercise daily lifestyle activity level (Step 4).
enum LifestyleActivityLevel {
  mostlySitting('mostly_sitting'),
  lightlyActive('lightly_active'),
  mostlyStanding('mostly_standing'),
  physicallyDemanding('physically_demanding');

  const LifestyleActivityLevel(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case LifestyleActivityLevel.mostlySitting:
        return l10n.onboardingLifestyleMostlySitting;
      case LifestyleActivityLevel.lightlyActive:
        return l10n.onboardingLifestyleLightlyActive;
      case LifestyleActivityLevel.mostlyStanding:
        return l10n.onboardingLifestyleMostlyStanding;
      case LifestyleActivityLevel.physicallyDemanding:
        return l10n.onboardingLifestylePhysicallyDemanding;
    }
  }
}

/// Self-reported sports experience level (Step 4).
enum SportsExperienceLevel {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced');

  const SportsExperienceLevel(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case SportsExperienceLevel.beginner:
        return l10n.onboardingExperienceBeginner;
      case SportsExperienceLevel.intermediate:
        return l10n.onboardingExperienceIntermediate;
      case SportsExperienceLevel.advanced:
        return l10n.onboardingExperienceAdvanced;
    }
  }
}

/// Canonical sport catalog codes (Decision A5: 15 values).
enum SportCode {
  swimming('swimming'),
  football('football'),
  basketball('basketball'),
  volleyball('volleyball'),
  tennis('tennis'),
  badminton('badminton'),
  running('running'),
  cyclingOutdoor('cycling_outdoor'),
  cyclingIndoor('cycling_indoor'),
  yoga('yoga'),
  pilates('pilates'),
  martialArts('martial_arts'),
  dance('dance'),
  hiking('hiking'),
  other('other');

  const SportCode(this.storageKey);

  final String storageKey;

  String localizedTitle(AppLocalizations l10n) {
    switch (this) {
      case SportCode.swimming:
        return l10n.sportSwimming;
      case SportCode.football:
        return l10n.sportFootball;
      case SportCode.basketball:
        return l10n.sportBasketball;
      case SportCode.volleyball:
        return l10n.sportVolleyball;
      case SportCode.tennis:
        return l10n.sportTennis;
      case SportCode.badminton:
        return l10n.sportBadminton;
      case SportCode.running:
        return l10n.sportRunning;
      case SportCode.cyclingOutdoor:
        return l10n.sportCyclingOutdoor;
      case SportCode.cyclingIndoor:
        return l10n.sportCyclingIndoor;
      case SportCode.yoga:
        return l10n.sportYoga;
      case SportCode.pilates:
        return l10n.sportPilates;
      case SportCode.martialArts:
        return l10n.sportMartialArts;
      case SportCode.dance:
        return l10n.sportDance;
      case SportCode.hiking:
        return l10n.sportHiking;
      case SportCode.other:
        return l10n.sportOther;
    }
  }
}

/// Individual sport entry in a user's weekly activity profile.
@immutable
class ActivitySportEntry {
  const ActivitySportEntry({
    required this.sportCode,
    required this.sessionsPerWeek,
    required this.minutesPerSession,
    this.id,
    this.customLabel,
  });

  final String? id;
  final SportCode sportCode;
  final String? customLabel;
  final int sessionsPerWeek;
  final int minutesPerSession;

  ActivitySportEntry copyWith({
    String? id,
    SportCode? sportCode,
    String? customLabel,
    bool clearCustomLabel = false,
    int? sessionsPerWeek,
    int? minutesPerSession,
  }) {
    final nextCode = sportCode ?? this.sportCode;
    return ActivitySportEntry(
      id: id ?? this.id,
      sportCode: nextCode,
      customLabel: clearCustomLabel || nextCode != SportCode.other
          ? null
          : (customLabel ?? this.customLabel),
      sessionsPerWeek: sessionsPerWeek ?? this.sessionsPerWeek,
      minutesPerSession: minutesPerSession ?? this.minutesPerSession,
    );
  }
}

/// Structured weekly activity profile collected in Step 4.
@immutable
class StructuredActivityProfile {
  const StructuredActivityProfile({
    this.lifestyleActivityLevel = LifestyleActivityLevel.mostlySitting,
    this.sportsExperienceLevel = SportsExperienceLevel.beginner,
    this.resistanceDaysPerWeek = 0,
    this.resistanceMinutesPerSession,
    this.cardioSessionsPerWeek = 0,
    this.cardioMinutesPerSession,
    this.walkingDaysPerWeek = 0,
    this.walkingMinutesPerWalkingDay,
    this.otherSports = const <ActivitySportEntry>[],
  });

  static const int maxOtherSports = 10;

  final LifestyleActivityLevel lifestyleActivityLevel;
  final SportsExperienceLevel sportsExperienceLevel;
  final int resistanceDaysPerWeek;
  final int? resistanceMinutesPerSession;
  final int cardioSessionsPerWeek;
  final int? cardioMinutesPerSession;
  final int walkingDaysPerWeek;
  final int? walkingMinutesPerWalkingDay;
  final List<ActivitySportEntry> otherSports;
}

/// Six steps of the CALORI onboarding workflow.
enum OnboardingStep {
  personalInfo,
  bodyMeasurements,
  fitnessGoals,
  activityLevel,
  goalPreferences,
  summary,
}

/// Domain model for Step 1: User personal information (metric units: cm).
@immutable
class UserProfile {
  const UserProfile({
    required this.displayName,
    required this.birthYear,
    required this.heightCm,
    required this.energyEstimationMethod,
    this.biologicalSex,
    this.dateOfBirth,
  });

  final String displayName;
  final int birthYear;
  final double heightCm;
  final EnergyEstimationMethod energyEstimationMethod;
  final BiologicalSex? biologicalSex;
  final DateTime? dateOfBirth;
}

/// Domain model for Step 2: Body measurements (metric units: kg, cm).
/// Optional fields remain `null` when omitted and are never replaced with assumed values.
@immutable
class BodyMeasurements {
  const BodyMeasurements({
    required this.currentWeightKg,
    this.waistCm,
    this.hipCm,
    this.neckCm,
    this.bodyFatPercentage,
  });

  final double currentWeightKg;
  final double? waistCm;
  final double? hipCm;
  final double? neckCm;
  final double? bodyFatPercentage;
}

/// Domain model for Steps 3 & 5: Fitness goal and goal preferences.
@immutable
class FitnessGoalPreferences {
  const FitnessGoalPreferences({
    required this.primaryGoal,
    required this.preferredPace,
    this.weightLossStrategy = WeightLossStrategy.standard,
    this.targetWeightKg,
    this.targetDateIso,
  });

  final FitnessGoalType primaryGoal;
  final GoalPace preferredPace;
  final WeightLossStrategy weightLossStrategy;
  final double? targetWeightKg;
  final String? targetDateIso;

  /// Returns `standard` whenever `primaryGoal != FitnessGoalType.loseWeight`.
  WeightLossStrategy get effectiveWeightLossStrategy =>
      primaryGoal == FitnessGoalType.loseWeight
          ? weightLossStrategy
          : WeightLossStrategy.standard;
}

/// Complete validated onboarding record (never auto-prescribes a definitive calorie target).
@immutable
class OnboardingRecord {
  const OnboardingRecord({
    required this.userProfile,
    required this.bodyMeasurements,
    required this.fitnessGoalPreferences,
    this.activityLevel,
    required this.confirmedPersonalizationNotice,
    required this.isCompleted,
    this.activityProfile = const StructuredActivityProfile(),
    this.initialMeasurementId,
  });

  final UserProfile userProfile;
  final BodyMeasurements bodyMeasurements;
  final FitnessGoalPreferences fitnessGoalPreferences;
  final ActivityLevel? activityLevel;
  final StructuredActivityProfile activityProfile;
  final String? initialMeasurementId;
  final bool confirmedPersonalizationNotice;
  final bool isCompleted;
}

/// Pure metric input validators for onboarding steps.
abstract final class OnboardingInputValidator {
  static bool isValidDisplayName(String? raw) {
    if (raw == null) return false;
    final trimmed = raw.trim();
    return trimmed.length >= 2 && trimmed.length <= 60;
  }

  static bool isValidBirthYear(String? raw, {int? referenceYear}) {
    if (raw == null) return false;
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return false;
    final currentYear = referenceYear ?? DateTime.now().year;
    final age = currentYear - parsed;
    return age >= 18 && age <= 100;
  }

  /// Exact 18+ birthday check (UX convenience; backend server UTC date remains authoritative).
  static bool isValidDateOfBirth(DateTime? dob, {DateTime? referenceDate}) {
    if (dob == null) return false;
    final today = referenceDate ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final dobDate = DateTime(dob.year, dob.month, dob.day);
    if (dobDate.isAfter(todayDate)) return false;
    var age = todayDate.year - dobDate.year;
    if (todayDate.month < dobDate.month ||
        (todayDate.month == dobDate.month && todayDate.day < dobDate.day)) {
      age -= 1;
    }
    return age >= 18 && age <= 100 && dobDate.year >= 1920;
  }

  static bool isValidHeightCm(String? raw) {
    if (raw == null) return false;
    final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    return parsed != null && parsed >= 100.0 && parsed <= 250.0;
  }

  static bool isValidWeightKg(String? raw) {
    if (raw == null) return false;
    final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    return parsed != null && parsed >= 30.0 && parsed <= 300.0;
  }

  static bool isValidOptionalRange(
    String? raw, {
    required double min,
    required double max,
  }) {
    if (raw == null || raw.trim().isEmpty) {
      return true;
    }
    final parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    return parsed != null && parsed >= min && parsed <= max;
  }

  static bool isValidOptionalFutureDateIso(
    String? raw, {
    DateTime? referenceDate,
  }) {
    if (raw == null || raw.trim().isEmpty) {
      return true;
    }
    final trimmed = raw.trim();
    final regex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (!regex.hasMatch(trimmed)) {
      return false;
    }
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) {
      return false;
    }
    final today = referenceDate ?? DateTime.now();
    final todayDateOnly = DateTime(today.year, today.month, today.day);
    return parsed.isAfter(todayDateOnly);
  }

  static double? parseOptionalDouble(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return double.tryParse(raw.trim().replaceAll(',', '.'));
  }

  /// Validates structured weekly activity profile ranges (D5/A6) and sport entries (A7/A9).
  static bool isValidActivityProfile({
    required int resistanceDaysPerWeek,
    required int? resistanceMinutesPerSession,
    required int cardioSessionsPerWeek,
    required int? cardioMinutesPerSession,
    required int walkingDaysPerWeek,
    required int? walkingMinutesPerWalkingDay,
    required List<ActivitySportEntry> otherSports,
  }) {
    if (resistanceDaysPerWeek < 0 || resistanceDaysPerWeek > 7) return false;
    if (resistanceDaysPerWeek == 0 && resistanceMinutesPerSession != null) {
      return false;
    }
    if (resistanceDaysPerWeek > 0 &&
        (resistanceMinutesPerSession == null ||
            resistanceMinutesPerSession < 15 ||
            resistanceMinutesPerSession > 240)) {
      return false;
    }

    if (cardioSessionsPerWeek < 0 || cardioSessionsPerWeek > 14) return false;
    if (cardioSessionsPerWeek == 0 && cardioMinutesPerSession != null) {
      return false;
    }
    if (cardioSessionsPerWeek > 0 &&
        (cardioMinutesPerSession == null ||
            cardioMinutesPerSession < 5 ||
            cardioMinutesPerSession > 240)) {
      return false;
    }

    if (walkingDaysPerWeek < 0 || walkingDaysPerWeek > 7) return false;
    if (walkingDaysPerWeek == 0 && walkingMinutesPerWalkingDay != null) {
      return false;
    }
    if (walkingDaysPerWeek > 0 &&
        (walkingMinutesPerWalkingDay == null ||
            walkingMinutesPerWalkingDay < 5 ||
            walkingMinutesPerWalkingDay > 240)) {
      return false;
    }

    return areOtherSportsValid(otherSports);
  }

  static bool areOtherSportsValid(List<ActivitySportEntry> entries) {
    if (entries.length > StructuredActivityProfile.maxOtherSports) {
      return false;
    }
    final seenCatalogSports = <SportCode>{};
    final seenCustomLabels = <String>{};

    for (final entry in entries) {
      if (entry.sessionsPerWeek < 1 || entry.sessionsPerWeek > 14) {
        return false;
      }
      if (entry.minutesPerSession < 5 || entry.minutesPerSession > 240) {
        return false;
      }
      if (entry.sportCode == SportCode.other) {
        final trimmed = entry.customLabel?.trim() ?? '';
        if (trimmed.isEmpty || trimmed.length > 60) {
          return false;
        }
        final lower = trimmed.toLowerCase();
        if (!seenCustomLabels.add(lower)) {
          return false;
        }
      } else {
        if (entry.customLabel != null && entry.customLabel!.trim().isNotEmpty) {
          return false;
        }
        if (!seenCatalogSports.add(entry.sportCode)) {
          return false;
        }
      }
    }
    return true;
  }
}
