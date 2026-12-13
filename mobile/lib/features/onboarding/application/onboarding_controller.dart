import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/network_providers.dart';
import '../../auth/application/auth_controller.dart';
import '../domain/onboarding_models.dart';
import '../domain/onboarding_repository.dart';
import '../domain/remote_user_onboarding_repository.dart';

/// Draft state for the 6-step onboarding flow.
///
/// Optional fields default to empty/`null` and are never silently replaced with
/// assumed numeric defaults.
@immutable
class OnboardingDraftState {
  const OnboardingDraftState({
    this.currentStep = OnboardingStep.personalInfo,
    this.displayName = '',
    this.birthYearInput = '',
    this.heightCmInput = '',
    this.energyEstimationMethod = EnergyEstimationMethod.weightBased,
    this.biologicalSex,
    this.currentWeightKgInput = '',
    this.waistCmInput = '',
    this.hipCmInput = '',
    this.neckCmInput = '',
    this.bodyFatPercentageInput = '',
    this.primaryGoal,
    this.activityLevel,
    this.lifestyleActivityLevel = LifestyleActivityLevel.mostlySitting,
    this.sportsExperienceLevel = SportsExperienceLevel.beginner,
    this.resistanceDaysPerWeek = 0,
    this.resistanceMinutesPerSession = 45,
    this.cardioSessionsPerWeek = 0,
    this.cardioMinutesPerSession = 30,
    this.walkingDaysPerWeek = 0,
    this.walkingMinutesPerWalkingDay = 30,
    this.otherSports = const <ActivitySportEntry>[],
    this.weightLossStrategy = WeightLossStrategy.standard,
    this.targetWeightKgInput = '',
    this.preferredPace = GoalPace.steady,
    this.targetDateIsoInput = '',
    this.confirmedPersonalizationNotice = false,
    this.completedRecord,
    this.isSubmitting = false,
    this.isCheckingStatus = false,
    this.statusCheckCompleted = false,
    this.statusCheckError,
    this.submissionError,
  });

  final OnboardingStep currentStep;

  // Step 1: Personal Info
  final String displayName;
  final String birthYearInput;
  final String heightCmInput;
  final EnergyEstimationMethod energyEstimationMethod;
  final BiologicalSex? biologicalSex;

  // Step 2: Body Measurements
  final String currentWeightKgInput;
  final String waistCmInput;
  final String hipCmInput;
  final String neckCmInput;
  final String bodyFatPercentageInput;

  // Step 3: Fitness Goals
  final FitnessGoalType? primaryGoal;

  // Step 4: Subjective Activity Level + Structured Weekly Activity Profile
  final ActivityLevel? activityLevel;
  final LifestyleActivityLevel lifestyleActivityLevel;
  final SportsExperienceLevel sportsExperienceLevel;
  final int resistanceDaysPerWeek;
  final int resistanceMinutesPerSession;
  final int cardioSessionsPerWeek;
  final int cardioMinutesPerSession;
  final int walkingDaysPerWeek;
  final int walkingMinutesPerWalkingDay;
  final List<ActivitySportEntry> otherSports;

  // Step 5: Goal Preferences
  final WeightLossStrategy weightLossStrategy;
  final String targetWeightKgInput;
  final GoalPace preferredPace;
  final String targetDateIsoInput;

  // Step 6: Summary & Confirmation
  final bool confirmedPersonalizationNotice;
  final OnboardingRecord? completedRecord;

  // Async Network & Submission Status
  final bool isSubmitting;
  final bool isCheckingStatus;
  final bool statusCheckCompleted;
  final String? statusCheckError;
  final String? submissionError;

  bool get isOnboardingComplete => completedRecord?.isCompleted ?? false;

  /// Builds the canonical [StructuredActivityProfile] where zero-frequency
  /// categories map their duration to `null` (Decision A8).
  StructuredActivityProfile get structuredActivityProfile =>
      StructuredActivityProfile(
        lifestyleActivityLevel: lifestyleActivityLevel,
        sportsExperienceLevel: sportsExperienceLevel,
        resistanceDaysPerWeek: resistanceDaysPerWeek,
        resistanceMinutesPerSession:
            resistanceDaysPerWeek > 0 ? resistanceMinutesPerSession : null,
        cardioSessionsPerWeek: cardioSessionsPerWeek,
        cardioMinutesPerSession:
            cardioSessionsPerWeek > 0 ? cardioMinutesPerSession : null,
        walkingDaysPerWeek: walkingDaysPerWeek,
        walkingMinutesPerWalkingDay:
            walkingDaysPerWeek > 0 ? walkingMinutesPerWalkingDay : null,
        otherSports: List.unmodifiable(otherSports),
      );

  OnboardingDraftState copyWith({
    OnboardingStep? currentStep,
    String? displayName,
    String? birthYearInput,
    String? heightCmInput,
    EnergyEstimationMethod? energyEstimationMethod,
    BiologicalSex? biologicalSex,
    bool clearBiologicalSex = false,
    String? currentWeightKgInput,
    String? waistCmInput,
    String? hipCmInput,
    String? neckCmInput,
    String? bodyFatPercentageInput,
    FitnessGoalType? primaryGoal,
    ActivityLevel? activityLevel,
    LifestyleActivityLevel? lifestyleActivityLevel,
    SportsExperienceLevel? sportsExperienceLevel,
    int? resistanceDaysPerWeek,
    int? resistanceMinutesPerSession,
    int? cardioSessionsPerWeek,
    int? cardioMinutesPerSession,
    int? walkingDaysPerWeek,
    int? walkingMinutesPerWalkingDay,
    List<ActivitySportEntry>? otherSports,
    WeightLossStrategy? weightLossStrategy,
    String? targetWeightKgInput,
    GoalPace? preferredPace,
    String? targetDateIsoInput,
    bool? confirmedPersonalizationNotice,
    OnboardingRecord? completedRecord,
    bool? isSubmitting,
    bool? isCheckingStatus,
    bool? statusCheckCompleted,
    String? statusCheckError,
    bool clearStatusCheckError = false,
    String? submissionError,
    bool clearSubmissionError = false,
  }) {
    return OnboardingDraftState(
      currentStep: currentStep ?? this.currentStep,
      displayName: displayName ?? this.displayName,
      birthYearInput: birthYearInput ?? this.birthYearInput,
      heightCmInput: heightCmInput ?? this.heightCmInput,
      energyEstimationMethod:
          energyEstimationMethod ?? this.energyEstimationMethod,
      biologicalSex:
          clearBiologicalSex ? null : (biologicalSex ?? this.biologicalSex),
      currentWeightKgInput: currentWeightKgInput ?? this.currentWeightKgInput,
      waistCmInput: waistCmInput ?? this.waistCmInput,
      hipCmInput: hipCmInput ?? this.hipCmInput,
      neckCmInput: neckCmInput ?? this.neckCmInput,
      bodyFatPercentageInput:
          bodyFatPercentageInput ?? this.bodyFatPercentageInput,
      primaryGoal: primaryGoal ?? this.primaryGoal,
      activityLevel: activityLevel ?? this.activityLevel,
      lifestyleActivityLevel:
          lifestyleActivityLevel ?? this.lifestyleActivityLevel,
      sportsExperienceLevel:
          sportsExperienceLevel ?? this.sportsExperienceLevel,
      resistanceDaysPerWeek:
          resistanceDaysPerWeek ?? this.resistanceDaysPerWeek,
      resistanceMinutesPerSession:
          resistanceMinutesPerSession ?? this.resistanceMinutesPerSession,
      cardioSessionsPerWeek:
          cardioSessionsPerWeek ?? this.cardioSessionsPerWeek,
      cardioMinutesPerSession:
          cardioMinutesPerSession ?? this.cardioMinutesPerSession,
      walkingDaysPerWeek: walkingDaysPerWeek ?? this.walkingDaysPerWeek,
      walkingMinutesPerWalkingDay:
          walkingMinutesPerWalkingDay ?? this.walkingMinutesPerWalkingDay,
      otherSports: otherSports ?? this.otherSports,
      weightLossStrategy: weightLossStrategy ?? this.weightLossStrategy,
      targetWeightKgInput: targetWeightKgInput ?? this.targetWeightKgInput,
      preferredPace: preferredPace ?? this.preferredPace,
      targetDateIsoInput: targetDateIsoInput ?? this.targetDateIsoInput,
      confirmedPersonalizationNotice:
          confirmedPersonalizationNotice ?? this.confirmedPersonalizationNotice,
      completedRecord: completedRecord ?? this.completedRecord,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isCheckingStatus: isCheckingStatus ?? this.isCheckingStatus,
      statusCheckCompleted:
          statusCheckCompleted ?? this.statusCheckCompleted,
      statusCheckError: clearStatusCheckError
          ? null
          : (statusCheckError ?? this.statusCheckError),
      submissionError: clearSubmissionError
          ? null
          : (submissionError ?? this.submissionError),
    );
  }
}

/// Provider for user onboarding repository adhering to the repository selection matrix:
/// - Scoped to the active authenticated user ID so switching accounts never leaks in-memory state.
/// - When `CALORI_DEVELOPMENT_MODE=true` (and debug build): Return `LocalDevelopmentUserOnboardingRepository`.
/// - When `CALORI_DEVELOPMENT_MODE=false` (or release build): Return `RemoteUserOnboardingRepository`.
/// - If unauthenticated and dev mode disabled: Remote API fails explicitly; never falls back to mock.
final userOnboardingRepositoryProvider = Provider<UserOnboardingRepository>((
  ref,
) {
  final isDevMode = ref.watch(caloriDevelopmentModeProvider);
  final effectiveDevMode = isDevMode && !kReleaseMode;
  // Watch active user ID to ensure each account gets an isolated repository instance.
  ref.watch(authControllerProvider.select((state) => state.currentUser?.id));

  if (effectiveDevMode) {
    return LocalDevelopmentUserOnboardingRepository(
      initialRecord: CaloriAppConfig.defaultDevelopmentOnboardingRecord,
    );
  }

  final apiClient = ref.watch(caloriApiClientProvider);
  return RemoteUserOnboardingRepository(apiClient);
});

/// Riverpod controller managing step validation, navigation, summary editing,
/// and onboarding completion.
class OnboardingController extends StateNotifier<OnboardingDraftState> {
  OnboardingController(
    this._repository, {
    bool isDevelopmentMode = false,
  }) : super(
          OnboardingDraftState(
            completedRecord: _repository.currentRecord,
            statusCheckCompleted: isDevelopmentMode,
          ),
        );

  final UserOnboardingRepository _repository;

  /// Asynchronously checks the remote onboarding completion status on startup.
  Future<void> checkOnboardingStatus() async {
    if (!mounted) return;
    state = state.copyWith(
      isCheckingStatus: true,
      clearStatusCheckError: true,
    );
    try {
      final record = await _repository.loadOnboardingRecord();
      if (!mounted) return;
      state = state.copyWith(
        isCheckingStatus: false,
        statusCheckCompleted: true,
        completedRecord: record,
        clearStatusCheckError: true,
      );
    } on CaloriUnauthorizedException {
      if (!mounted) return;
      state = state.copyWith(
        isCheckingStatus: false,
        statusCheckCompleted: true,
        completedRecord: null,
        clearStatusCheckError: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isCheckingStatus: false,
        statusCheckCompleted: false,
        statusCheckError: _translateStatusError(e),
      );
    }
  }

  static String _translateStatusError(Object error) {
    if (error is CaloriNetworkException) {
      return 'İnternet bağlantısı kurulamadı. Lütfen ağınızı kontrol edip tekrar deneyin.';
    } else if (error is CaloriTimeoutException) {
      return 'Sunucu yanıt vermedi (zaman aşımı). Lütfen tekrar deneyin.';
    } else if (error is CaloriServerException) {
      return 'Sunucu hatası (${error.statusCode}). Lütfen daha sonra tekrar deneyin.';
    } else if (error is CaloriApiException) {
      return error.message;
    }
    return error.toString();
  }

  void updatePersonalInfo({
    String? displayName,
    String? birthYearInput,
    String? heightCmInput,
    EnergyEstimationMethod? energyEstimationMethod,
    BiologicalSex? biologicalSex,
    bool clearBiologicalSex = false,
  }) {
    final nextMethod = energyEstimationMethod ?? state.energyEstimationMethod;
    state = state.copyWith(
      displayName: displayName,
      birthYearInput: birthYearInput,
      heightCmInput: heightCmInput,
      energyEstimationMethod: nextMethod,
      biologicalSex: biologicalSex,
      clearBiologicalSex:
          clearBiologicalSex || !nextMethod.requiresBiologicalSex,
    );
  }

  void updateBodyMeasurements({
    String? currentWeightKgInput,
    String? waistCmInput,
    String? hipCmInput,
    String? neckCmInput,
    String? bodyFatPercentageInput,
  }) {
    state = state.copyWith(
      currentWeightKgInput: currentWeightKgInput,
      waistCmInput: waistCmInput,
      hipCmInput: hipCmInput,
      neckCmInput: neckCmInput,
      bodyFatPercentageInput: bodyFatPercentageInput,
    );
  }

  void selectPrimaryGoal(FitnessGoalType goal) {
    state = state.copyWith(
      primaryGoal: goal,
      weightLossStrategy: goal == FitnessGoalType.loseWeight
          ? state.weightLossStrategy
          : WeightLossStrategy.standard,
    );
  }

  void selectActivityLevel(ActivityLevel level) {
    state = state.copyWith(activityLevel: level);
  }

  void selectLifestyleActivityLevel(LifestyleActivityLevel level) {
    state = state.copyWith(lifestyleActivityLevel: level);
  }

  void selectSportsExperienceLevel(SportsExperienceLevel level) {
    state = state.copyWith(sportsExperienceLevel: level);
  }

  void setResistanceDaysPerWeek(int days) {
    state = state.copyWith(resistanceDaysPerWeek: days.clamp(0, 7));
  }

  void setResistanceMinutesPerSession(int minutes) {
    state = state.copyWith(resistanceMinutesPerSession: minutes.clamp(15, 240));
  }

  void setCardioSessionsPerWeek(int sessions) {
    state = state.copyWith(cardioSessionsPerWeek: sessions.clamp(0, 14));
  }

  void setCardioMinutesPerSession(int minutes) {
    state = state.copyWith(cardioMinutesPerSession: minutes.clamp(5, 240));
  }

  void setWalkingDaysPerWeek(int days) {
    state = state.copyWith(walkingDaysPerWeek: days.clamp(0, 7));
  }

  void setWalkingMinutesPerWalkingDay(int minutes) {
    state = state.copyWith(walkingMinutesPerWalkingDay: minutes.clamp(5, 240));
  }

  void addOtherSport({
    SportCode? sportCode,
    String? customLabel,
    int sessionsPerWeek = 2,
    int minutesPerSession = 45,
  }) {
    if (state.otherSports.length >= StructuredActivityProfile.maxOtherSports) {
      return;
    }
    final usedCatalogCodes = state.otherSports
        .where((s) => s.sportCode != SportCode.other)
        .map((s) => s.sportCode)
        .toSet();
    final resolvedCode = sportCode ??
        SportCode.values.firstWhere(
          (c) => c != SportCode.other && !usedCatalogCodes.contains(c),
          orElse: () => SportCode.other,
        );
    final nextList = <ActivitySportEntry>[
      ...state.otherSports,
      ActivitySportEntry(
        sportCode: resolvedCode,
        customLabel: resolvedCode == SportCode.other ? (customLabel ?? '') : null,
        sessionsPerWeek: sessionsPerWeek.clamp(1, 14),
        minutesPerSession: minutesPerSession.clamp(5, 240),
      ),
    ];
    state = state.copyWith(otherSports: List.unmodifiable(nextList));
  }

  void updateOtherSport(int index, ActivitySportEntry updated) {
    if (index < 0 || index >= state.otherSports.length) return;
    final nextList = List<ActivitySportEntry>.from(state.otherSports);
    nextList[index] = ActivitySportEntry(
      id: updated.id,
      sportCode: updated.sportCode,
      customLabel: updated.sportCode == SportCode.other
          ? updated.customLabel
          : null,
      sessionsPerWeek: updated.sessionsPerWeek.clamp(1, 14),
      minutesPerSession: updated.minutesPerSession.clamp(5, 240),
    );
    state = state.copyWith(otherSports: List.unmodifiable(nextList));
  }

  void removeOtherSport(int index) {
    if (index < 0 || index >= state.otherSports.length) return;
    final nextList = List<ActivitySportEntry>.from(state.otherSports)
      ..removeAt(index);
    state = state.copyWith(otherSports: List.unmodifiable(nextList));
  }

  void selectWeightLossStrategy(WeightLossStrategy strategy) {
    state = state.copyWith(
      weightLossStrategy: state.primaryGoal == FitnessGoalType.loseWeight
          ? strategy
          : WeightLossStrategy.standard,
    );
  }

  void updateGoalPreferences({
    String? targetWeightKgInput,
    GoalPace? preferredPace,
    WeightLossStrategy? weightLossStrategy,
    String? targetDateIsoInput,
  }) {
    final nextStrategy = weightLossStrategy ?? state.weightLossStrategy;
    state = state.copyWith(
      targetWeightKgInput: targetWeightKgInput,
      preferredPace: preferredPace,
      weightLossStrategy: state.primaryGoal == FitnessGoalType.loseWeight
          ? nextStrategy
          : WeightLossStrategy.standard,
      targetDateIsoInput: targetDateIsoInput,
    );
  }

  void setPersonalizationNoticeConfirmed(bool confirmed) {
    state = state.copyWith(confirmedPersonalizationNotice: confirmed);
  }

  /// Jump directly to a specific step (e.g., when tapping "Edit" on the Summary screen).
  void goToStep(OnboardingStep step) {
    state = state.copyWith(currentStep: step);
  }

  void previousStep() {
    final currentIndex = state.currentStep.index;
    if (currentIndex > 0) {
      state = state.copyWith(
        currentStep: OnboardingStep.values[currentIndex - 1],
      );
    }
  }

  bool isStepValid(OnboardingStep step) {
    switch (step) {
      case OnboardingStep.personalInfo:
        final sexOk = !state.energyEstimationMethod.requiresBiologicalSex ||
            state.biologicalSex != null;
        return OnboardingInputValidator.isValidDisplayName(state.displayName) &&
            OnboardingInputValidator.isValidBirthYear(state.birthYearInput) &&
            OnboardingInputValidator.isValidHeightCm(state.heightCmInput) &&
            sexOk;
      case OnboardingStep.bodyMeasurements:
        return OnboardingInputValidator.isValidWeightKg(
              state.currentWeightKgInput,
            ) &&
            OnboardingInputValidator.isValidOptionalRange(
              state.waistCmInput,
              min: 40.0,
              max: 200.0,
            ) &&
            OnboardingInputValidator.isValidOptionalRange(
              state.hipCmInput,
              min: 50.0,
              max: 220.0,
            ) &&
            OnboardingInputValidator.isValidOptionalRange(
              state.neckCmInput,
              min: 20.0,
              max: 70.0,
            ) &&
            OnboardingInputValidator.isValidOptionalRange(
              state.bodyFatPercentageInput,
              min: 3.0,
              max: 65.0,
            );
      case OnboardingStep.fitnessGoals:
        return state.primaryGoal != null;
      case OnboardingStep.activityLevel:
        final ap = state.structuredActivityProfile;
        return OnboardingInputValidator.isValidActivityProfile(
          resistanceDaysPerWeek: ap.resistanceDaysPerWeek,
          resistanceMinutesPerSession: ap.resistanceMinutesPerSession,
          cardioSessionsPerWeek: ap.cardioSessionsPerWeek,
          cardioMinutesPerSession: ap.cardioMinutesPerSession,
          walkingDaysPerWeek: ap.walkingDaysPerWeek,
          walkingMinutesPerWalkingDay: ap.walkingMinutesPerWalkingDay,
          otherSports: ap.otherSports,
        );
      case OnboardingStep.goalPreferences:
        final requiresTarget =
            state.primaryGoal?.requiresTargetWeight ?? false;
        final targetWeightValid = requiresTarget
            ? OnboardingInputValidator.isValidWeightKg(
                state.targetWeightKgInput,
              )
            : OnboardingInputValidator.isValidOptionalRange(
                state.targetWeightKgInput,
                min: 30.0,
                max: 300.0,
              );
        return targetWeightValid &&
            OnboardingInputValidator.isValidOptionalFutureDateIso(
              state.targetDateIsoInput,
            );
      case OnboardingStep.summary:
        return state.confirmedPersonalizationNotice;
    }
  }

  bool advanceToNextStepIfValid() {
    if (!isStepValid(state.currentStep)) {
      return false;
    }
    final currentIndex = state.currentStep.index;
    if (currentIndex < OnboardingStep.values.length - 1) {
      state = state.copyWith(
        currentStep: OnboardingStep.values[currentIndex + 1],
      );
      return true;
    }
    return false;
  }

  Future<OnboardingRecord?> completeOnboarding() async {
    if (state.isSubmitting) {
      return null;
    }

    final alreadyCompleted = state.completedRecord ?? _repository.currentRecord;
    if (alreadyCompleted != null && alreadyCompleted.isCompleted) {
      state = state.copyWith(
        isSubmitting: false,
        completedRecord: alreadyCompleted,
        statusCheckCompleted: true,
        clearSubmissionError: true,
      );
      return alreadyCompleted;
    }

    for (final step in OnboardingStep.values) {
      if (!isStepValid(step)) {
        return null;
      }
    }

    final isRetryAfterError = state.submissionError != null;

    state = state.copyWith(
      isSubmitting: true,
      clearSubmissionError: true,
    );

    try {
      if (isRetryAfterError) {
        try {
          final existingRemote = await _repository.loadOnboardingRecord();
          if (existingRemote != null && existingRemote.isCompleted) {
            state = state.copyWith(
              isSubmitting: false,
              completedRecord: existingRemote,
              statusCheckCompleted: true,
              clearSubmissionError: true,
            );
            return existingRemote;
          }
        } catch (_) {
          // If remote status check fails or returns 404, proceed with PUT submission.
        }
      }

      final record = OnboardingRecord(
        userProfile: UserProfile(
          displayName: state.displayName.trim(),
          birthYear: int.parse(state.birthYearInput.trim()),
          heightCm: double.parse(state.heightCmInput.trim().replaceAll(',', '.')),
          energyEstimationMethod: state.energyEstimationMethod,
          biologicalSex: state.energyEstimationMethod.requiresBiologicalSex
              ? state.biologicalSex
              : null,
        ),
        bodyMeasurements: BodyMeasurements(
          currentWeightKg: double.parse(
            state.currentWeightKgInput.trim().replaceAll(',', '.'),
          ),
          waistCm: OnboardingInputValidator.parseOptionalDouble(
            state.waistCmInput,
          ),
          hipCm: OnboardingInputValidator.parseOptionalDouble(state.hipCmInput),
          neckCm: OnboardingInputValidator.parseOptionalDouble(state.neckCmInput),
          bodyFatPercentage: OnboardingInputValidator.parseOptionalDouble(
            state.bodyFatPercentageInput,
          ),
        ),
        fitnessGoalPreferences: FitnessGoalPreferences(
          primaryGoal: state.primaryGoal!,
          preferredPace: state.preferredPace,
          weightLossStrategy: state.primaryGoal == FitnessGoalType.loseWeight
              ? state.weightLossStrategy
              : WeightLossStrategy.standard,
          targetWeightKg: OnboardingInputValidator.parseOptionalDouble(
            state.targetWeightKgInput,
          ),
          targetDateIso: state.targetDateIsoInput.trim().isEmpty
              ? null
              : state.targetDateIsoInput.trim(),
        ),
        activityLevel: state.activityLevel,
        activityProfile: state.structuredActivityProfile,
        confirmedPersonalizationNotice: state.confirmedPersonalizationNotice,
        isCompleted: true,
      );

      await _repository.saveOnboardingRecord(record);
      final finalRecord = _repository.currentRecord ?? record;
      state = state.copyWith(
        isSubmitting: false,
        completedRecord: finalRecord,
        statusCheckCompleted: true,
        clearSubmissionError: true,
      );
      return finalRecord;
    } on CaloriUnauthorizedException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        submissionError:
            'Oturum süresi doldu. Lütfen tekrar giriş yapın. (${e.message})',
      );
      return null;
    } on CaloriValidationException catch (e) {
      String message = e.message;
      if (e.details is List && (e.details as List).isNotEmpty) {
        final first = (e.details as List).first;
        if (first is Map && first['msg'] != null) {
          message = 'Doğrulama hatası: ${first['msg']}';
        }
      }
      state = state.copyWith(
        isSubmitting: false,
        submissionError: message,
      );
      return null;
    } on CaloriNotFoundException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        submissionError: 'Kullanıcı profili bulunamadı. (${e.message})',
      );
      return null;
    } on CaloriNetworkException {
      state = state.copyWith(
        isSubmitting: false,
        submissionError:
            'Ağ bağlantı hatası. Lütfen internetinizi kontrol edin ve tekrar deneyin.',
      );
      return null;
    } on CaloriTimeoutException {
      state = state.copyWith(
        isSubmitting: false,
        submissionError:
            'Sunucu yanıt vermedi (zaman aşımı). Lütfen tekrar deneyin.',
      );
      return null;
    } on CaloriHttpException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        submissionError: 'Sunucu hatası (${e.statusCode}): ${e.message}',
      );
      return null;
    } on CaloriApiException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        submissionError: 'API hatası: ${e.message}',
      );
      return null;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        submissionError: 'Beklenmeyen bir hata oluştu: $e',
      );
      return null;
    }
  }

  /// Updates personal information on an existing completed [OnboardingRecord]
  /// (used by the Profile Dashboard editor).
  Future<OnboardingRecord?> updateCompletedPersonalInfo({
    required String displayName,
    required int birthYear,
    required double heightCm,
    required EnergyEstimationMethod energyEstimationMethod,
    BiologicalSex? biologicalSex,
  }) async {
    final existing = state.completedRecord ?? _repository.currentRecord;
    if (existing == null) return null;

    if (!OnboardingInputValidator.isValidDisplayName(displayName) ||
        !OnboardingInputValidator.isValidBirthYear(birthYear.toString()) ||
        !OnboardingInputValidator.isValidHeightCm(heightCm.toString())) {
      return null;
    }
    if (energyEstimationMethod.requiresBiologicalSex && biologicalSex == null) {
      return null;
    }

    final updated = OnboardingRecord(
      userProfile: UserProfile(
        displayName: displayName.trim(),
        birthYear: birthYear,
        heightCm: double.parse(heightCm.toStringAsFixed(1)),
        energyEstimationMethod: energyEstimationMethod,
        biologicalSex: energyEstimationMethod.requiresBiologicalSex
            ? biologicalSex
            : null,
      ),
      bodyMeasurements: existing.bodyMeasurements,
      fitnessGoalPreferences: existing.fitnessGoalPreferences,
      activityLevel: existing.activityLevel,
      activityProfile: existing.activityProfile,
      initialMeasurementId: existing.initialMeasurementId,
      confirmedPersonalizationNotice: existing.confirmedPersonalizationNotice,
      isCompleted: true,
    );

    await _repository.saveOnboardingRecord(updated);
    state = state.copyWith(completedRecord: updated);
    return updated;
  }

  /// Updates fitness goals, activity level, and energy estimation preferences
  /// on an existing completed [OnboardingRecord].
  ///
  /// Never automatically modifies confirmed calorie targets.
  Future<OnboardingRecord?> updateCompletedGoals({
    required FitnessGoalType primaryGoal,
    required GoalPace preferredPace,
    ActivityLevel? activityLevel,
    double? targetWeightKg,
    String? targetDateIso,
    EnergyEstimationMethod? energyEstimationMethod,
    BiologicalSex? biologicalSex,
  }) async {
    final existing = state.completedRecord ?? _repository.currentRecord;
    if (existing == null) return null;

    if (primaryGoal.requiresTargetWeight &&
        (targetWeightKg == null ||
            !OnboardingInputValidator.isValidWeightKg(
              targetWeightKg.toString(),
            ))) {
      return null;
    }
    if (targetWeightKg != null &&
        !OnboardingInputValidator.isValidWeightKg(targetWeightKg.toString())) {
      return null;
    }
    final normalizedDate =
        (targetDateIso == null || targetDateIso.trim().isEmpty)
            ? null
            : targetDateIso.trim();
    if (!OnboardingInputValidator.isValidOptionalFutureDateIso(
      normalizedDate,
    )) {
      return null;
    }

    final nextMethod =
        energyEstimationMethod ?? existing.userProfile.energyEstimationMethod;
    final nextSex = nextMethod.requiresBiologicalSex
        ? (biologicalSex ??
            existing.userProfile.biologicalSex ??
            BiologicalSex.male)
        : null;

    final updated = OnboardingRecord(
      userProfile: UserProfile(
        displayName: existing.userProfile.displayName,
        birthYear: existing.userProfile.birthYear,
        heightCm: existing.userProfile.heightCm,
        energyEstimationMethod: nextMethod,
        biologicalSex: nextSex,
      ),
      bodyMeasurements: existing.bodyMeasurements,
      fitnessGoalPreferences: FitnessGoalPreferences(
        primaryGoal: primaryGoal,
        preferredPace: preferredPace,
        weightLossStrategy: primaryGoal == FitnessGoalType.loseWeight
            ? existing.fitnessGoalPreferences.weightLossStrategy
            : WeightLossStrategy.standard,
        targetWeightKg: targetWeightKg != null
            ? double.parse(targetWeightKg.toStringAsFixed(1))
            : null,
        targetDateIso: normalizedDate,
      ),
      activityLevel: activityLevel ?? existing.activityLevel,
      activityProfile: existing.activityProfile,
      initialMeasurementId: existing.initialMeasurementId,
      confirmedPersonalizationNotice: existing.confirmedPersonalizationNotice,
      isCompleted: true,
    );

    await _repository.saveOnboardingRecord(updated);
    state = state.copyWith(completedRecord: updated);
    return updated;
  }

  /// Updates canonical metric body measurements on an existing completed [OnboardingRecord].
  ///
  /// Optional values (`waistCm`, `hipCm`, `neckCm`, `bodyFatPercentage`) remain `null`
  /// when omitted and are never coerced to zero.
  Future<OnboardingRecord?> updateCompletedBodyMeasurements({
    required double currentWeightKg,
    double? heightCm,
    double? waistCm,
    double? hipCm,
    double? neckCm,
    double? bodyFatPercentage,
  }) async {
    final existing = state.completedRecord ?? _repository.currentRecord;
    if (existing == null) return null;

    if (!OnboardingInputValidator.isValidWeightKg(currentWeightKg.toString())) {
      return null;
    }
    final nextHeight = heightCm ?? existing.userProfile.heightCm;
    if (!OnboardingInputValidator.isValidHeightCm(nextHeight.toString())) {
      return null;
    }
    if (waistCm != null && (waistCm < 40.0 || waistCm > 200.0)) return null;
    if (hipCm != null && (hipCm < 50.0 || hipCm > 220.0)) return null;
    if (neckCm != null && (neckCm < 20.0 || neckCm > 70.0)) return null;
    if (bodyFatPercentage != null &&
        (bodyFatPercentage < 3.0 || bodyFatPercentage > 65.0)) {
      return null;
    }

    final updated = OnboardingRecord(
      userProfile: UserProfile(
        displayName: existing.userProfile.displayName,
        birthYear: existing.userProfile.birthYear,
        heightCm: double.parse(nextHeight.toStringAsFixed(1)),
        energyEstimationMethod: existing.userProfile.energyEstimationMethod,
        biologicalSex: existing.userProfile.biologicalSex,
      ),
      bodyMeasurements: BodyMeasurements(
        currentWeightKg: double.parse(currentWeightKg.toStringAsFixed(1)),
        waistCm: waistCm != null
            ? double.parse(waistCm.toStringAsFixed(1))
            : null,
        hipCm: hipCm != null ? double.parse(hipCm.toStringAsFixed(1)) : null,
        neckCm: neckCm != null ? double.parse(neckCm.toStringAsFixed(1)) : null,
        bodyFatPercentage: bodyFatPercentage != null
            ? double.parse(bodyFatPercentage.toStringAsFixed(1))
            : null,
      ),
      fitnessGoalPreferences: existing.fitnessGoalPreferences,
      activityLevel: existing.activityLevel,
      confirmedPersonalizationNotice: existing.confirmedPersonalizationNotice,
      isCompleted: true,
    );

    await _repository.saveOnboardingRecord(updated);
    state = state.copyWith(completedRecord: updated);
    return updated;
  }

  /// Clears any cached onboarding record and resets controller state on sign-out.
  Future<void> clearOnboardingState() async {
    await _repository.clearOnboardingRecord();
    state = const OnboardingDraftState();
  }
}

final onboardingControllerProvider =
    StateNotifierProvider<OnboardingController, OnboardingDraftState>((ref) {
  final repository = ref.watch(userOnboardingRepositoryProvider);
  final isDevMode = ref.watch(caloriDevelopmentModeProvider);
  final isAuthenticated = ref.watch(
    authControllerProvider.select((state) => state.isAuthenticated),
  );
  final activeUserId = ref.watch(
    authControllerProvider.select((state) => state.currentUser?.id),
  );
  final effectiveDevMode = isDevMode && !kReleaseMode;

  if (!effectiveDevMode && (!isAuthenticated || activeUserId == null)) {
    unawaited(repository.clearOnboardingRecord());
    return OnboardingController(
      repository,
      isDevelopmentMode: false,
    );
  }

  final controller = OnboardingController(
    repository,
    isDevelopmentMode: effectiveDevMode,
  );
  if (!effectiveDevMode && isAuthenticated) {
    Future.microtask(() => controller.checkOnboardingStatus());
  }
  return controller;
});
