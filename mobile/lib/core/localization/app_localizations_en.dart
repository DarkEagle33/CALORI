// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'CALORI';

  @override
  String get homePlaceholderTitle => 'CALORI Foundation Ready';

  @override
  String get homePlaceholderSubtitle =>
      'AI-powered Fitness & Nutrition architecture initialized.';

  @override
  String get navHome => 'Home';

  @override
  String get navNutrition => 'Nutrition';

  @override
  String get navWorkout => 'Workout';

  @override
  String get navAnalytics => 'Analytics';

  @override
  String get navProfile => 'Profile';

  @override
  String get aiAssistantTitle => 'CALORI AI Assistant';

  @override
  String get aiAssistantSubtitle =>
      'Ask Kibo & CALORI AI about meals, macros, or recovery';

  @override
  String get aiAssistantEntryAction => 'Open AI Assistant';

  @override
  String get aiAssistantPlaceholderBody =>
      'AI Assistant integration is prepared as a modular entry point. Live LLM provider calls are deferred to the AI integration phase.';

  @override
  String get themeAmberWarm => 'Amber Warm Premium';

  @override
  String get themeGreenNatural => 'Green Natural Premium';

  @override
  String get themeDeepBlue => 'Deep Blue Premium';

  @override
  String get themeTealTurquoise => 'Teal & Turquoise Premium';

  @override
  String get homeDailyCalorieTitle => 'Daily Calorie Summary';

  @override
  String get homeDailyCalorieSubtitle =>
      '1,480 / 2,150 kcal • 670 kcal remaining';

  @override
  String get homeMacroSummaryTitle => 'Macronutrient Summary';

  @override
  String get homeMacroProtein => 'Protein';

  @override
  String get homeMacroCarbs => 'Carbs';

  @override
  String get homeMacroFat => 'Fat';

  @override
  String get homeWaterCardTitle => 'Hydration';

  @override
  String get homeWaterCardValue => '1.8 / 2.5 L';

  @override
  String get homeActivityCardTitle => 'Daily Activity';

  @override
  String get homeActivityCardValue => '7,840 steps';

  @override
  String get homeWorkoutSummaryTitle => 'Today\'s Workout Summary';

  @override
  String get homeWorkoutSummarySubtitle =>
      'Upper Body Hypertrophy • 45 min planned';

  @override
  String get homeWeightTrendTitle => 'Weight Trend Preview';

  @override
  String get homeWeightTrendSubtitle => '74.2 kg • -0.4 kg over 7 days (Mock)';

  @override
  String get homeAdaptiveCalorieTitle => 'Adaptive Calorie System';

  @override
  String get homeAdaptiveCalorieSubtitle =>
      'Estimated TDEE: 2,420 kcal • Target dynamically balanced';

  @override
  String get nutritionOverviewTitle => 'Daily Meal Overview';

  @override
  String get nutritionOverviewSubtitle =>
      '3 of 4 meals logged • 1,480 kcal recorded (Mock)';

  @override
  String get nutritionCategoriesTitle => 'Meal Categories';

  @override
  String get nutritionMealBreakfast => 'Breakfast';

  @override
  String get nutritionMealLunch => 'Lunch';

  @override
  String get nutritionMealDinner => 'Dinner';

  @override
  String get nutritionMealSnacks => 'Snacks';

  @override
  String get nutritionLogFoodAction => 'Log Food Item';

  @override
  String get nutritionCameraTitle => 'Camera & Photo Meal Analysis';

  @override
  String get nutritionCameraSubtitle =>
      'Snap a meal photo for instant portion & macro estimation (Placeholder)';

  @override
  String get workoutSummaryTitle => 'Workout Overview';

  @override
  String get workoutSummarySubtitle =>
      '4 sessions completed this week • Recovery optimal';

  @override
  String get workoutStartAction => 'Start Workout Session';

  @override
  String get workoutExercisesTitle => 'Planned Exercises (Placeholder)';

  @override
  String get workoutExercise1 => 'Incline Dumbbell Press • 4 x 10';

  @override
  String get workoutExercise2 => 'Seated Cable Row • 4 x 12';

  @override
  String get workoutExercise3 => 'Lateral Raise & Core Mobility • 3 x 15';

  @override
  String get analyticsWeightTitle => 'Weight Trend (7-Day Placeholder)';

  @override
  String get analyticsWeightSubtitle =>
      'Rolling 7-day average vs raw daily check-ins';

  @override
  String get analyticsNutritionTitle => 'Nutrition Consistency Summary';

  @override
  String get analyticsNutritionSubtitle =>
      '92% macro adherence • 2,110 kcal weekly average';

  @override
  String get analyticsActivityTitle => 'Activity & Performance';

  @override
  String get analyticsActivitySubtitle =>
      'Training volume +8% • Daily step goal met 6/7 days';

  @override
  String get profileUserSummaryTitle => 'Alex Mercer (Mock Profile)';

  @override
  String get profileUserSummarySubtitle =>
      'Balanced Cut Goal • 14-day consistency streak';

  @override
  String get profileGoalsEntry => 'Goals & Body Measurements';

  @override
  String get profileGoalsEntrySubtitle =>
      'Target weight, macro split & body metrics';

  @override
  String get profileThemeEntry => 'Theme Selection';

  @override
  String get profileThemeEntrySubtitle =>
      'Switch between 4 Balanced Premium palettes';

  @override
  String get profileCompanionEntry => 'Kibo Companion Settings';

  @override
  String get profileCompanionEntrySubtitle =>
      'Preview animation states & interaction preferences';

  @override
  String get profileAiProviderEntry => 'AI Provider Settings';

  @override
  String get profileAiProviderEntrySubtitle =>
      'Model routing & assistant preferences (Placeholder)';

  @override
  String get kiboName => 'Kibo';

  @override
  String get kiboRoleBadge => 'Red Panda Coach • Rive Slot Ready';

  @override
  String get kiboExpandAction => 'Interact';

  @override
  String get kiboCollapseAction => 'Minimize';

  @override
  String get kiboMsgHome =>
      'You\'re right on pace today! Keep your hydration steady this afternoon.';

  @override
  String get kiboMsgNutrition =>
      'Logging meals consistently helps the Adaptive Calorie System stay accurate.';

  @override
  String get kiboMsgWorkout =>
      'Green headband on! Ready for your upper-body session whenever you are.';

  @override
  String get kiboMsgAnalytics =>
      'Your 7-day rolling weight trend looks smooth and sustainable.';

  @override
  String get kiboMsgProfile =>
      'Try switching themes—my forest-green outfit and golden paw stay consistent!';

  @override
  String get welcomeTitle => 'Welcome to CALORI';

  @override
  String get welcomeSubtitle =>
      'Balanced nutrition, adaptive energy insights, and mindful training with Kibo.';

  @override
  String get welcomePersonalizationNotice =>
      'Your onboarding details are used solely to personalize fitness and nutrition guidance. CALORI does not diagnose health conditions or provide medical advice.';

  @override
  String get welcomeGetStartedAction => 'Create Account';

  @override
  String get welcomeLoginAction => 'Log In';

  @override
  String get welcomeDevPreviewOnboardingAction =>
      'Preview Onboarding (Dev Mode)';

  @override
  String get authEmailLabel => 'Email Address';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordHint => 'At least 8 characters';

  @override
  String get authConfirmPasswordLabel => 'Confirm Password';

  @override
  String get authShowPasswordTooltip => 'Show password';

  @override
  String get authHidePasswordTooltip => 'Hide password';

  @override
  String get authSignUpTitle => 'Create Your CALORI Account';

  @override
  String get authSignUpSubtitle =>
      'Start your personalized fitness and nutrition journey.';

  @override
  String get authSignUpSubmit => 'Sign Up';

  @override
  String get authHaveAccountPrompt => 'Already have an account? Log In';

  @override
  String get authLoginTitle => 'Welcome Back';

  @override
  String get authLoginSubtitle =>
      'Sign in to access your profile and adaptive goals.';

  @override
  String get authLoginSubmit => 'Log In';

  @override
  String get authForgotPasswordLink => 'Forgot Password?';

  @override
  String get authNeedAccountPrompt => 'Need an account? Sign Up';

  @override
  String get authForgotTitle => 'Reset Password';

  @override
  String get authForgotSubtitle =>
      'Enter your email address to request a password reset link.';

  @override
  String get authForgotSubmit => 'Send Reset Request';

  @override
  String get authBackToLogin => 'Back to Log In';

  @override
  String get authErrorEmailRequired => 'Please enter a valid email address.';

  @override
  String get authErrorPasswordLength =>
      'Password must be at least 8 characters and include letters and numbers.';

  @override
  String get authErrorPasswordMismatch => 'Passwords do not match.';

  @override
  String get authSupabaseNotConnectedBanner =>
      'Supabase Auth is not connected in this build. Live sign-in is disabled; use the explicitly marked Development Mock mode for UI testing.';

  @override
  String get authDevSignInAction => 'Continue with Development Mock Account';

  @override
  String get authErrorInvalidCredentials => 'Invalid email or password.';

  @override
  String get authErrorEmailInUse =>
      'An account with this email address already exists.';

  @override
  String get authErrorEmailConfirmationRequired =>
      'Please check your inbox to confirm your email before signing in.';

  @override
  String get authErrorNetwork =>
      'Network error. Please check your internet connection and try again.';

  @override
  String get authErrorRateLimit =>
      'Too many requests. Please wait a moment and try again.';

  @override
  String get authErrorGeneric => 'Authentication failed. Please try again.';

  @override
  String get authResetSuccessBanner =>
      'If an account exists for this email, password reset instructions have been sent.';

  @override
  String get authEmailConfirmationBanner =>
      'Registration successful! Please check your email to confirm your account.';

  @override
  String get onboardingAppBarTitle => 'Profile & Goal Setup';

  @override
  String get onboardingStep1Title => 'Step 1 of 6 • Personal Information';

  @override
  String get onboardingStep2Title => 'Step 2 of 6 • Body Measurements';

  @override
  String get onboardingStep3Title => 'Step 3 of 6 • Fitness Goals';

  @override
  String get onboardingStep4Title => 'Step 4 of 6 • Activity Level';

  @override
  String get onboardingStep5Title => 'Step 5 of 6 • Goal Preferences';

  @override
  String get onboardingStep6Title => 'Step 6 of 6 • Review & Confirm';

  @override
  String get onboardingDisplayNameLabel => 'Display Name';

  @override
  String get onboardingBirthYearLabel => 'Birth Year (YYYY)';

  @override
  String get onboardingHeightCmLabel => 'Height (cm)';

  @override
  String get onboardingEnergyMethodLabel => 'Energy Estimation Method';

  @override
  String get onboardingMethodWeightBased =>
      'Standard Weight-Based (Requires Biological Sex)';

  @override
  String get onboardingMethodLeanMass =>
      'Lean Body Mass-Based (Biological Sex Not Required)';

  @override
  String get onboardingSexExplanation =>
      'Biological sex is requested only when using weight-based resting energy equations that apply sex-specific constants.';

  @override
  String get onboardingSexFemale => 'Female';

  @override
  String get onboardingSexMale => 'Male';

  @override
  String get onboardingWeightKgLabel => 'Current Weight (kg)';

  @override
  String get onboardingWaistCmLabel => 'Waist Circumference (cm, Optional)';

  @override
  String get onboardingHipCmLabel => 'Hip Circumference (cm, Optional)';

  @override
  String get onboardingNeckCmLabel => 'Neck Circumference (cm, Optional)';

  @override
  String get onboardingBodyFatPctLabel => 'Body Fat % (Optional)';

  @override
  String get onboardingGoalLoseWeight => 'Lose Weight';

  @override
  String get onboardingGoalMaintainWeight => 'Maintain Weight';

  @override
  String get onboardingGoalGainWeight => 'Gain Weight';

  @override
  String get onboardingGoalBuildMuscle => 'Build Muscle';

  @override
  String get onboardingGoalImproveFitness => 'Improve General Fitness';

  @override
  String get onboardingActivitySedentary => 'Sedentary';

  @override
  String get onboardingActivitySedentaryDesc =>
      'Desk job with minimal planned physical activity.';

  @override
  String get onboardingActivityLight => 'Lightly Active';

  @override
  String get onboardingActivityLightDesc =>
      'Light walking or gentle exercise 1–3 days per week.';

  @override
  String get onboardingActivityModerate => 'Moderately Active';

  @override
  String get onboardingActivityModerateDesc =>
      'Structured workouts or active movement 3–5 days per week.';

  @override
  String get onboardingActivityVery => 'Very Active';

  @override
  String get onboardingActivityVeryDesc =>
      'High-effort training or sports 6–7 days per week.';

  @override
  String get onboardingActivityExtreme => 'Extremely Active';

  @override
  String get onboardingActivityExtremeDesc =>
      'Intense daily training or physically demanding occupation.';

  @override
  String get onboardingTargetWeightKgLabel => 'Target Weight (kg)';

  @override
  String get onboardingTargetWeightOptionalLabel =>
      'Target Weight (kg, Optional for this goal)';

  @override
  String get onboardingPaceLabel => 'Preferred Pace';

  @override
  String get onboardingPaceGradual => 'Gradual & Sustainable';

  @override
  String get onboardingPaceSteady => 'Balanced & Steady';

  @override
  String get onboardingPaceFocused => 'Focused & Structured';

  @override
  String get onboardingTargetDateLabel => 'Target Date (YYYY-MM-DD, Optional)';

  @override
  String get onboardingSummaryDisclaimer =>
      'This information personalizes your fitness and nutrition experience. CALORI does not automatically prescribe a definitive calorie target or provide medical diagnosis.';

  @override
  String get onboardingSummaryConfirmCheckbox =>
      'I confirm these details and understand that CALORI guidance is informational and not medical advice.';

  @override
  String get onboardingEditSectionAction => 'Edit';

  @override
  String get onboardingBackAction => 'Back';

  @override
  String get onboardingNextAction => 'Continue';

  @override
  String get onboardingCompleteAction => 'Complete Onboarding';

  @override
  String get onboardingNotProvided => 'Not provided';

  @override
  String get onboardingErrorName =>
      'Please enter a display name (2–60 characters).';

  @override
  String get onboardingErrorBirthYear =>
      'Enter a valid birth year (age 18–100).';

  @override
  String get onboardingErrorHeight =>
      'Enter a realistic height between 100 and 250 cm.';

  @override
  String get onboardingErrorSexRequired =>
      'Please select biological sex for the weight-based estimation method, or switch to the lean-mass method.';

  @override
  String get onboardingErrorWeight =>
      'Enter a realistic weight between 30 and 300 kg.';

  @override
  String get onboardingErrorOptionalWaist =>
      'Optional waist measurement must be between 40 and 200 cm.';

  @override
  String get onboardingErrorOptionalHip =>
      'Optional hip measurement must be between 50 and 220 cm.';

  @override
  String get onboardingErrorOptionalNeck =>
      'Optional neck measurement must be between 20 and 70 cm.';

  @override
  String get onboardingErrorOptionalBodyFat =>
      'Optional body fat must be between 3% and 65%.';

  @override
  String get onboardingErrorGoalRequired =>
      'Please select a primary fitness goal.';

  @override
  String get onboardingErrorActivityRequired =>
      'Please select your baseline activity level.';

  @override
  String get onboardingErrorTargetWeight =>
      'Enter a realistic target weight between 30 and 300 kg.';

  @override
  String get onboardingErrorTargetDate =>
      'Optional target date must be in YYYY-MM-DD format and in the future.';

  @override
  String get onboardingErrorConfirmRequired =>
      'Please confirm the summary notice before completing onboarding.';

  @override
  String get kiboOnboardingWelcome =>
      'Hi! I\'m Kibo. Let\'s set up your profile at your own pace.';

  @override
  String get kiboOnboardingPersonal =>
      'We only ask for what helps tailor your experience—metric units (cm, kg) are ready.';

  @override
  String get kiboOnboardingGoals =>
      'Pick the primary goal that feels most sustainable for you right now!';

  @override
  String get kiboOnboardingSummary =>
      'Everything looks clear and well-balanced! Confirm whenever you\'re ready.';

  @override
  String get nutritionDateToday => 'Today';

  @override
  String get nutritionDatePrevTooltip => 'Previous day';

  @override
  String get nutritionDateNextTooltip => 'Next day';

  @override
  String get nutritionDevMockBadge => 'DEV MOCK DATA • LOCAL CATALOG';

  @override
  String get nutritionCalorieConsumedLabel => 'Consumed';

  @override
  String get nutritionCalorieTargetLabel => 'Daily Target';

  @override
  String get nutritionCalorieRemainingLabel => 'Remaining';

  @override
  String get nutritionCalorieOverTargetLabel => 'Above Target';

  @override
  String get nutritionNoTargetSetNote =>
      'No daily calorie target is active yet. Adaptive targets are configured separately—logged intake is tracked without assuming a zero target.';

  @override
  String get nutritionToggleSampleTargetAction =>
      'Toggle Dev Sample Target (2,100 kcal / 140g Protein)';

  @override
  String get nutritionClearSampleTargetAction => 'Clear Dev Sample Target';

  @override
  String nutritionMealsLoggedCount(int loggedCount) {
    return '$loggedCount of 4 meal categories have entries';
  }

  @override
  String get nutritionWaterSectionTitle => 'Water Intake';

  @override
  String get nutritionWaterSectionSubtitle =>
      'Track daily hydration in milliliters';

  @override
  String get nutritionWaterAdd250Action => '+250 ml';

  @override
  String get nutritionWaterResetAction => 'Reset';

  @override
  String get nutritionCategoryEmptyState =>
      'No foods logged in this meal category yet.';

  @override
  String get nutritionSearchSheetTitle => 'Food Search & Details';

  @override
  String get nutritionSearchCatalogDisclaimer =>
      'Development Local Food Catalog — Values are per 100g for UI testing and are not a verified clinical database.';

  @override
  String get nutritionSearchInputHint =>
      'Search foods by name (e.g., Chicken, Oats, Salmon)...';

  @override
  String get nutritionSearchNoResults =>
      'No matching foods found in the local development catalog.';

  @override
  String get nutritionFoodDetailTitle => 'Food Details & Portion';

  @override
  String get nutritionDefaultServingLabel => 'Standard serving';

  @override
  String get nutritionPer100gLabel => 'Per 100 g reference';

  @override
  String get nutritionPortionGramsLabel => 'Portion Size (g)';

  @override
  String get nutritionTargetMealCategoryLabel => 'Meal Category';

  @override
  String get nutritionCalculatedMacrosTitle =>
      'Calculated Nutrition for Selected Portion';

  @override
  String get nutritionConfirmAddFoodAction => 'Add to Meal';

  @override
  String get nutritionEditMealItemTitle => 'Edit Food Portion & Category';

  @override
  String get nutritionSaveChangesAction => 'Save Changes';

  @override
  String get nutritionDeleteItemTooltip => 'Delete food item';

  @override
  String get nutritionEditItemTooltip => 'Edit portion or move category';

  @override
  String get nutritionAiPhotoCardTitle => 'AI Food Photo Analysis';

  @override
  String get nutritionAiPhotoCardSubtitle =>
      'Simulate camera or gallery meal analysis with editable portions and explicit confirmation';

  @override
  String get nutritionAiCameraAction => 'Analyze from Camera (Mock)';

  @override
  String get nutritionAiGalleryAction => 'Analyze from Gallery (Mock)';

  @override
  String get nutritionAiSheetTitle => 'AI Meal Photo Analysis (Dev Mock)';

  @override
  String get nutritionAiMockDisclaimer =>
      'Development Mock Estimate — AI estimates are never auto-saved. Review and adjust gram portions before confirming.';

  @override
  String get nutritionAiImagePreviewLabel =>
      'Selected Meal Photo Preview (Simulated)';

  @override
  String get nutritionAiAnalyzingStatus =>
      'Kibo & CALORI Vision are analyzing food items and estimating gram portions...';

  @override
  String get nutritionAiDetectedFoodsTitle =>
      'Detected Food Items (Unconfirmed)';

  @override
  String get nutritionAiConfirmSaveAction => 'Confirm & Save to Meal Diary';

  @override
  String get nutritionAiDiscardAction => 'Discard Estimate';

  @override
  String get nutritionAiRetakeAction => 'Retake / Choose Another';

  @override
  String get nutritionAiClearImageAction => 'Clear Photo';

  @override
  String get nutritionAiImageSanitizedBadge => 'Sanitized JPEG • EXIF stripped';

  @override
  String get nutritionAiImagePreparationStatus =>
      'Image prepared & sanitized for AI recognition. Backend vision pipeline connection will be enabled in Package 5B.';

  @override
  String get nutritionAiPermissionCameraDenied =>
      'Camera permission was denied. Please allow camera access in Settings to capture meal photos.';

  @override
  String get nutritionAiPermissionGalleryDenied =>
      'Photo gallery access was denied. Please allow gallery access in Settings to select meal photos.';

  @override
  String get nutritionAiImageProcessingError =>
      'Unable to process selected image. Please try another photo.';

  @override
  String get nutritionErrorInvalidPortion =>
      'Please enter a valid portion greater than 0 g (up to 5,000 g).';

  @override
  String get nutritionStatusCardTitle => 'Logging Status & Integrity';

  @override
  String get nutritionStatusBadgeNoRecords => 'No Records';

  @override
  String get nutritionStatusBadgePartial => 'Logging in Progress';

  @override
  String get nutritionStatusBadgeCompleted => 'Day Completed';

  @override
  String get nutritionStatusBadgeConfirmedZero => 'Fasting (0 kcal Confirmed)';

  @override
  String get nutritionStatusExplanationNoRecords =>
      'No meals logged for this date. Days without records are excluded from energy calibration.';

  @override
  String get nutritionStatusExplanationPartial =>
      'Day is currently open. Log your meals and mark the day completed when finished.';

  @override
  String get nutritionStatusExplanationCompleted =>
      'All meals for this day are confirmed. This day is included in energy calibration.';

  @override
  String get nutritionStatusExplanationConfirmedZero =>
      'Zero calorie intake is explicitly confirmed for this date. Fasting days are included in calibration as 0 kcal.';

  @override
  String get nutritionCompleteDayAction => 'Complete Day';

  @override
  String get nutritionReopenDayAction => 'Reopen Day';

  @override
  String get nutritionConfirmZeroAction => 'Confirm Fasting (0 kcal)';

  @override
  String get nutritionRevokeZeroAction => 'Cancel Fasting';

  @override
  String get nutritionEmptyDayCannotCompleteError =>
      'Add at least one meal before completing the day.';

  @override
  String get nutritionMealsExistCannotConfirmZeroError =>
      'Cannot confirm zero intake when meals are already logged.';

  @override
  String get kiboNutritionPhotoAnalyzing =>
      'I\'m examining your meal photo and estimating the portion weights right now...';

  @override
  String get kiboNutritionPhotoCompleted =>
      'Photo analysis complete! Take a curious look at the detected items and adjust grams before confirming.';

  @override
  String get kiboNutritionProteinGoalReached =>
      'Great consistency! You\'ve reached your daily protein target.';

  @override
  String get kiboNutritionOverCalorieTarget =>
      'This meal brings today\'s intake above your current calorie reference—totally okay! Every data point helps us understand your rhythm.';

  @override
  String get kiboNutritionMealConfirmed =>
      'Meal confirmed and added to your diary! Your daily totals are updated.';

  @override
  String get workoutDevMockBadge => 'DEV MOCK WORKOUT DATA • LOCAL STORAGE';

  @override
  String get workoutActiveSessionTitle => 'Active Workout Session';

  @override
  String get workoutContinueAction => 'Resume Active Workout';

  @override
  String get workoutWeeklyOverviewTitle => 'Weekly Workout Activity';

  @override
  String get workoutWeeklyOverviewSubtitle =>
      'Deterministic summary of completed sessions (no calorie burn estimation)';

  @override
  String get workoutMetricSessions => 'Sessions';

  @override
  String get workoutMetricDuration => 'Duration';

  @override
  String get workoutMetricCompletedSets => 'Completed Sets';

  @override
  String get workoutMetricExercises => 'Exercises';

  @override
  String get workoutMetricTotalVolume => 'Total Volume';

  @override
  String get workoutMetricTotalReps => 'Total Reps';

  @override
  String workoutTodaySummaryCompleted(int setsCount, String volumeKg) {
    return 'Today\'s session logged • $setsCount completed sets • $volumeKg kg volume';
  }

  @override
  String get workoutTodaySummaryNone =>
      'No completed workout recorded for today yet. Start a session whenever you\'re ready.';

  @override
  String get workoutHistorySectionTitle => 'Recent Workout History';

  @override
  String get workoutHistorySectionSubtitle =>
      'Date-organized log of completed sessions and exercise progression';

  @override
  String get workoutHistoryEmptyState =>
      'No workout history recorded yet. Start your first workout session to track sets and volume.';

  @override
  String get workoutToggleSampleHistoryAction => 'Restore Dev Sample History';

  @override
  String get workoutClearSampleHistoryAction =>
      'Clear History (Preview Empty State)';

  @override
  String get workoutBrowseCatalogAction => 'Browse Exercise Catalog';

  @override
  String get workoutPersonalRecordsTitle => 'Personal Records (PRs)';

  @override
  String get workoutPersonalRecordsSubtitle =>
      'Directly recorded max weight & volume vs estimated 1RM';

  @override
  String get workoutPersonalRecordsEmpty =>
      'Complete a set with weight and repetitions to establish your first personal record.';

  @override
  String get workoutPrDirectBadge => 'Recorded Max';

  @override
  String get workoutPrEstimated1RmLabel => 'Est. 1RM';

  @override
  String get workoutCatalogSheetTitle => 'Exercise Catalog (Dev Local)';

  @override
  String get workoutCatalogDisclaimer =>
      'Development Local Exercise Catalog — Provided for UI testing and not a verified clinical or professional exercise database.';

  @override
  String get workoutCatalogSearchHint =>
      'Search exercises by name (e.g., Bench, Squat, Row)...';

  @override
  String get workoutFilterAllMuscleGroups => 'All Muscles';

  @override
  String get workoutFilterAllEquipment => 'All Equipment';

  @override
  String get workoutCatalogNoResults =>
      'No exercises match the selected search and filters.';

  @override
  String get workoutAddExerciseToSessionAction => 'Add to Workout';

  @override
  String get workoutActiveLoggerSheetTitle => 'Workout Session Logger';

  @override
  String get workoutSessionNotesHint =>
      'Optional workout notes (e.g., energy level, tempo focus)...';

  @override
  String get workoutDurationMinutesLabel => 'Workout Duration (min)';

  @override
  String get workoutAddExerciseButton => 'Add Exercise';

  @override
  String get workoutRestBetweenSetsAction => 'Rest Timer / Recover';

  @override
  String get workoutFinishSessionAction => 'Finish Workout';

  @override
  String get workoutDiscardSessionAction => 'Discard Workout';

  @override
  String get workoutNoExercisesInSession =>
      'No exercises added yet. Tap \'Add Exercise\' to select from the catalog.';

  @override
  String get workoutMoveUpTooltip => 'Move exercise up';

  @override
  String get workoutMoveDownTooltip => 'Move exercise down';

  @override
  String get workoutRemoveExerciseTooltip => 'Remove exercise';

  @override
  String get workoutAddSetAction => 'Add Set';

  @override
  String get workoutSetHeader => 'Set';

  @override
  String get workoutWeightKgLabel => 'Weight (kg)';

  @override
  String get workoutRepsLabel => 'Reps';

  @override
  String get workoutRpeLabel => 'RPE (1–10)';

  @override
  String get workoutSetNotesHint => 'Optional set note';

  @override
  String get workoutMarkSetCompletedTooltip => 'Toggle set completed';

  @override
  String get workoutEditSetAction => 'Edit Set';

  @override
  String get workoutDeleteSetTooltip => 'Delete set';

  @override
  String get workoutIncompleteSetsNotice =>
      'Only sets explicitly marked as completed contribute to workout volume, set totals, and personal records.';

  @override
  String get workoutErrorInvalidSetValues =>
      'Enter valid weight (0–1,000 kg), repetitions (1–500), and optional RPE (1.0–10.0).';

  @override
  String get workoutDetailSheetTitle => 'Workout Session Details';

  @override
  String get workoutComparePerformanceTitle =>
      'Cross-Session Performance Comparison';

  @override
  String get workoutMuscleChest => 'Chest';

  @override
  String get workoutMuscleBack => 'Back';

  @override
  String get workoutMuscleShoulders => 'Shoulders';

  @override
  String get workoutMuscleBiceps => 'Biceps';

  @override
  String get workoutMuscleTriceps => 'Triceps';

  @override
  String get workoutMuscleLegs => 'Legs';

  @override
  String get workoutMuscleGlutes => 'Glutes';

  @override
  String get workoutMuscleCore => 'Core';

  @override
  String get workoutMuscleFullBody => 'Full Body';

  @override
  String get workoutEquipBarbell => 'Barbell';

  @override
  String get workoutEquipDumbbell => 'Dumbbell';

  @override
  String get workoutEquipCable => 'Cable';

  @override
  String get workoutEquipMachine => 'Machine';

  @override
  String get workoutEquipKettlebell => 'Kettlebell';

  @override
  String get workoutEquipBodyweight => 'Bodyweight';

  @override
  String get kiboWorkoutStarted =>
      'Headband on! Let\'s focus on clean form and steady breathing this session.';

  @override
  String get kiboWorkoutSetCompleted =>
      'Set logged! Great control—take a mindful breath before your next effort.';

  @override
  String get kiboWorkoutCompleted =>
      'Workout complete! Every completed set is saved to your training log.';

  @override
  String get kiboWorkoutPersonalRecord =>
      'New Personal Record achieved! Your consistent effort is paying off.';

  @override
  String get kiboWorkoutResting =>
      'Resting between sets helps your muscles recover for the next quality effort.';

  @override
  String get kiboWorkoutDiscarded =>
      'Session discarded—no problem at all! Listening to your schedule and body always comes first.';

  @override
  String get analyticsDevMockBadge =>
      'DEV MOCK ANALYTICS • DETERMINISTIC AGGREGATION';

  @override
  String get analyticsRangeDaily => 'Daily (1D)';

  @override
  String get analyticsRangeWeekly => 'Weekly (7D)';

  @override
  String get analyticsRangeMonthly => 'Monthly (30D)';

  @override
  String get analyticsLogWeightAction => 'Log Weight';

  @override
  String get analyticsWeightEmptyState =>
      'No weight measurements recorded yet. Log your current weight in kg to start tracking.';

  @override
  String get analyticsWeightInsufficientTrend =>
      'At least 3 weight measurements are required to compute a smoothed trend. Short-term day-to-day shifts mostly reflect hydration and digestion.';

  @override
  String get analyticsWeightLatestLabel => 'Latest Weight';

  @override
  String get analyticsWeightChangePrevLabel => 'vs Previous';

  @override
  String get analyticsWeightWeeklyAvgLabel => 'Weekly Average';

  @override
  String get analyticsWeightSmoothedLabel => 'Smoothed Trend';

  @override
  String get analyticsWeightRawLabel => 'Raw Check-ins';

  @override
  String get analyticsWeightGoalProgressLabel => 'Goal Alignment';

  @override
  String get analyticsWeightGoalOnTrack =>
      'Aligned with your selected goal pace';

  @override
  String get analyticsWeightGoalStable =>
      'Stable within normal daily hydration variance';

  @override
  String get analyticsWeightGoalNeedsData =>
      'More check-ins needed to evaluate goal trend';

  @override
  String get analyticsWeightFluctuationNote =>
      'Note: Day-to-day weight changes reflect water balance, glycogen, and food mass—not exclusively fat loss or muscle gain.';

  @override
  String get analyticsWeightHistoryTitle => 'Weight Measurement Log';

  @override
  String get analyticsWeightDateLabel => 'Measurement Date (YYYY-MM-DD)';

  @override
  String get analyticsWeightInputLabel => 'Body Weight (kg)';

  @override
  String get analyticsWeightNotesHint =>
      'Optional note (e.g., morning check-in, post-travel)...';

  @override
  String get analyticsWeightErrorInvalid =>
      'Enter a realistic weight (30–300 kg) and valid non-future date (YYYY-MM-DD).';

  @override
  String get analyticsWeightErrorDuplicate =>
      'A measurement already exists for this date. Edit the existing entry instead.';

  @override
  String get analyticsToggleSampleDataAction =>
      'Toggle Dev Dataset Mode (Sufficient vs Insufficient)';

  @override
  String get analyticsEnergyCardTitle =>
      'Adaptive Energy & Calibration Architecture';

  @override
  String get analyticsEnergyCardSubtitle =>
      'Evidence-based analysis • Targets never change without your explicit approval';

  @override
  String analyticsCalibrationProgressLabel(int observedDays) {
    return 'Calibration Window: $observedDays / 30 days observed';
  }

  @override
  String get analyticsEnergyDisclaimer =>
      'Energy expenditure estimates are rough analytical approximations affected by water shifts, logging completeness, and observation length—not direct clinical metabolic measurements. Missing activity days are never treated as zero activity.';

  @override
  String get analyticsEnergyInsufficientState =>
      'Insufficient evidence to propose a calorie target adjustment. Continue logging meals and weight check-ins.';

  @override
  String get analyticsRecommendationPendingTitle =>
      'Proposed Calorie Target Recommendation (Pending Approval)';

  @override
  String get analyticsRecommendationApprovedBadge => 'Approved by User';

  @override
  String get analyticsRecommendationRejectedBadge =>
      'Rejected by User (Target Unchanged)';

  @override
  String get analyticsRecommendationPreviousTarget => 'Previous Target';

  @override
  String get analyticsRecommendationProposedTarget => 'Proposed Target';

  @override
  String get analyticsRecommendationEstExpenditure => 'Est. Expenditure';

  @override
  String get analyticsRecommendationConfidence => 'Confidence';

  @override
  String get analyticsRecommendationCompleteness => 'Data Completeness';

  @override
  String get analyticsRecommendationMethod => 'Method / Version';

  @override
  String get analyticsApproveRecommendationAction => 'Approve & Apply Target';

  @override
  String get analyticsRejectRecommendationAction => 'Reject Recommendation';

  @override
  String get analyticsNutritionAvgCalories => 'Avg Logged Intake';

  @override
  String get analyticsNutritionLoggingConsistency => 'Logging Consistency';

  @override
  String analyticsNutritionLoggedDaysValue(int loggedDays, int totalDays) {
    return '$loggedDays of $totalDays days logged (missing days are never counted as 0 kcal)';
  }

  @override
  String get analyticsNutritionEmptyState =>
      'No confirmed nutrition logs in the selected date range.';

  @override
  String get analyticsWaterTrendTitle => 'Hydration Summary';

  @override
  String get analyticsWorkoutFrequencyLabel => 'Sessions in Range';

  @override
  String get analyticsWorkoutTotalVolumeLabel => 'Completed Volume';

  @override
  String get analyticsStrengthProgressTitle => 'Exercise Strength Progression';

  @override
  String get analyticsWorkoutEmptyState =>
      'No completed workouts in the selected date range.';

  @override
  String get kiboAnalyticsWeightRecorded =>
      'Weight check-in saved! Remember that daily numbers naturally ebb and flow with hydration.';

  @override
  String get kiboAnalyticsWeeklySummary =>
      'Your weekly progress summary is ready—let\'s look at the smoothed trend together.';

  @override
  String get kiboAnalyticsWorkoutConsistency =>
      'Great training consistency this week! Completed sets are building a clear progression curve.';

  @override
  String get kiboAnalyticsNutritionIncomplete =>
      'A few days have partial meal logs—no stress at all! Logging when you can helps refine our energy picture.';

  @override
  String get kiboAnalyticsRecommendationAvailable =>
      'An evidence-based calorie target recommendation is ready for your review. You\'re always in charge of approving or rejecting it!';

  @override
  String get kiboAnalyticsInsufficientEvidence =>
      'We\'re still gathering enough meal and weight data before suggesting any target adjustments—steady and patient!';

  @override
  String profileCompletionLabel(int percent, int filled, int total) {
    return 'Profile Completion: $percent% ($filled/$total fields)';
  }

  @override
  String get profileEditPersonalInfoAction => 'Edit Personal Info';

  @override
  String profileAgeYearsValue(int age, int birthYear) {
    return '$age yrs (Born $birthYear)';
  }

  @override
  String get profileEmailLabel => 'Email';

  @override
  String get profileEmailUnavailable => 'Not available';

  @override
  String get profileAgeLabel => 'Age / Birth Year';

  @override
  String get profileLatestWeightSourceNote =>
      'Synced from latest valid weight check-in';

  @override
  String get profileGoalsSectionTitle => 'Goals & Energy Preferences';

  @override
  String get profileGoalsSectionSubtitle =>
      'Target weight, pace, activity level, and energy calculation method';

  @override
  String get profileEditGoalsAction => 'Edit Goals';

  @override
  String get profileGoalTargetChangeNotice =>
      'Updating profile goals refines analytics and progress tracking. It never automatically overwrites your calorie target.';

  @override
  String get profileMeasurementsSectionTitle => 'Body Measurements';

  @override
  String get profileMeasurementsSectionSubtitle =>
      'Canonical metric storage with optional body circumference tracking';

  @override
  String get profileEditMeasurementsAction => 'Edit Measurements';

  @override
  String get profileClearOptionalMeasurementsAction => 'Clear Optional Fields';

  @override
  String get profileLanguageTitle => 'Application Language';

  @override
  String get profileLanguageSubtitle =>
      'Switch between English and Turkish immediately';

  @override
  String get profileLanguageEnglish => 'English';

  @override
  String get profileLanguageTurkish => 'Türkçe (Turkish)';

  @override
  String get profileUnitsSectionTitle => 'Measurement Units';

  @override
  String get profileUnitsSectionSubtitle =>
      'Display and input unit system (canonical values are stored in metric)';

  @override
  String get profileUnitsMetric => 'Metric (kg, cm)';

  @override
  String get profileUnitsImperial => 'Imperial (lb, ft/in)';

  @override
  String get profileUnitsCanonicalNote =>
      'Canonical domain data is always stored in metric (kg, cm) to prevent rounding drift across calculations.';

  @override
  String get profileNotificationsSectionTitle => 'Notification Preferences';

  @override
  String get profileNotificationsSectionSubtitle =>
      'Configure local reminder preferences for meals, hydration, and training';

  @override
  String get profileNotificationsArchitectureNote =>
      'Preference storage and UI only: OS push/local notification scheduling will be connected in a future infrastructure task.';

  @override
  String get profileNotifMeals => 'Meal Logging Reminders';

  @override
  String get profileNotifWater => 'Water Hydration Reminders';

  @override
  String get profileNotifWorkout => 'Workout Session Reminders';

  @override
  String get profileNotifProgress => 'Weekly Progress Summaries';

  @override
  String get profileNotifKibo => 'Kibo Companion Check-ins';

  @override
  String get profileKiboPreferencesTitle => 'Kibo Companion Preferences';

  @override
  String get profileKiboPreferencesSubtitle =>
      'Customize Kibo\'s interaction frequency, personality, and proactive reactions';

  @override
  String get profileKiboFrequencyLabel => 'Interaction Frequency';

  @override
  String get profileKiboFreqBalanced => 'Balanced';

  @override
  String get profileKiboFreqMinimal => 'Minimal';

  @override
  String get profileKiboFreqActive => 'Active';

  @override
  String get profileKiboPersonalityLabel => 'Communication Personality';

  @override
  String get profileKiboPersonalityFriendly => 'Friendly';

  @override
  String get profileKiboPersonalityAnalytical => 'Analytical';

  @override
  String get profileKiboPersonalityEnergetic => 'Energetic';

  @override
  String get profileKiboPersonalitySupportive => 'Supportive';

  @override
  String get profileKiboProactiveLabel => 'Proactive Contextual Reactions';

  @override
  String get profileKiboProactiveSubtitle =>
      'Allow Kibo to react automatically when logging meals, sets, or weight';

  @override
  String get profileKiboBubbleLabel => 'Show Companion Speech Bubble';

  @override
  String get profileKiboStatePreviewLabel => 'Animation State Preview';

  @override
  String get profileAiProviderConfigAction => 'Configure Provider Architecture';

  @override
  String get profileAiProviderStatusDisconnected =>
      'Disconnected • Not Configured';

  @override
  String get profileAiProviderOpenAi => 'OpenAI (Architecture Slot)';

  @override
  String get profileAiProviderGemini => 'Google Gemini (Architecture Slot)';

  @override
  String get profileAiProviderCustom => 'Custom API Provider';

  @override
  String get profileAiProviderBackendNote =>
      'Security Policy: Production AI API credentials must be managed by the CALORI backend proxy. Plaintext API keys are never stored or logged on client devices.';

  @override
  String get profileAiProviderEndpointLabel =>
      'Optional Backend Proxy / Custom Endpoint Hint';

  @override
  String get profileAiProviderNoLiveCallsNote =>
      'No live external AI API calls or paid billing are active in this build.';

  @override
  String get profileAccountPrivacyTitle => 'Account & Privacy';

  @override
  String get profileAccountPrivacySubtitle =>
      'Session status, data privacy boundaries, and account actions';

  @override
  String get profileAccountUserIdLabel => 'User ID';

  @override
  String get profileAccountModeLabel => 'Session Mode';

  @override
  String get profileAccountModeDevMock =>
      'Development Mock Session (Bypass Active)';

  @override
  String get profileAccountModeProduction => 'Standard Authenticated Session';

  @override
  String get profilePrivacySummaryText =>
      'Your nutrition, workout, and body measurement logs are stored locally during development. Missing optional measurements remain null and are never fabricated.';

  @override
  String get profileDataExportAction => 'Export Personal Data';

  @override
  String get profileDataExportPlaceholderMsg =>
      'Your personal data is exported in JSON format.';

  @override
  String get profileDeleteAccountAction => 'Delete Account Permanently';

  @override
  String get profileDeleteAccountPlaceholderMsg =>
      'Your account and all associated data will be permanently deleted.';

  @override
  String get profileSignOutAction => 'Sign Out';

  @override
  String get profileSaveSuccessMsg => 'Changes saved successfully.';

  @override
  String get profileLabelHeight => 'Height';

  @override
  String get profileLabelWeight => 'Current Weight';

  @override
  String get profileLabelGoal => 'Primary Goal';

  @override
  String get profileLabelActivity => 'Activity Level';

  @override
  String get profileLabelTargetWeight => 'Target Weight';

  @override
  String get profileLabelTargetDate => 'Target Date';

  @override
  String get profileLabelWaist => 'Waist';

  @override
  String get profileLabelHip => 'Hip';

  @override
  String get profileLabelNeck => 'Neck';

  @override
  String get profileLabelBodyFat => 'Body Fat';

  @override
  String get profileLabelSex => 'Biological Sex';

  @override
  String get onboardingWeightLossStrategyLabel => 'Weight Loss Strategy';

  @override
  String get onboardingWeightLossStrategyStandardTitle =>
      'Standard weight loss';

  @override
  String get onboardingWeightLossStrategyStandardDesc =>
      'Balanced weight reduction with a sustainable calorie deficit.';

  @override
  String get onboardingWeightLossStrategyMusclePreservationTitle =>
      'Lose weight while preserving muscle mass';

  @override
  String get onboardingWeightLossStrategyMusclePreservationDesc =>
      'Prioritize preserving lean muscle mass while focusing on fat loss.';

  @override
  String get onboardingSubjectiveActivitySectionTitle =>
      'Overall Perceived Activity Level';

  @override
  String get onboardingSubjectiveActivitySectionSubtitle =>
      'How would you describe your overall weekly movement pace?';

  @override
  String get onboardingLifestyleSectionTitle =>
      'Daily Lifestyle (Outside Workouts)';

  @override
  String get onboardingLifestyleMostlySitting => 'Mostly Sitting';

  @override
  String get onboardingLifestyleLightlyActive => 'Lightly Active';

  @override
  String get onboardingLifestyleMostlyStanding => 'Mostly Standing';

  @override
  String get onboardingLifestylePhysicallyDemanding => 'Physically Demanding';

  @override
  String get onboardingSportsExperienceSectionTitle =>
      'Sports Experience Level';

  @override
  String get onboardingExperienceBeginner => 'Beginner';

  @override
  String get onboardingExperienceIntermediate => 'Intermediate';

  @override
  String get onboardingExperienceAdvanced => 'Advanced';

  @override
  String get onboardingStructuredActivitySectionTitle =>
      'Structured Weekly Activity Profile';

  @override
  String get onboardingResistanceCardTitle => 'Resistance / Weight Training';

  @override
  String get onboardingResistanceFrequencyLabel =>
      'Training days per week (0–7)';

  @override
  String get onboardingResistanceDurationLabel =>
      'Avg. duration per session (min)';

  @override
  String get onboardingCardioCardTitle => 'Cardio';

  @override
  String get onboardingCardioFrequencyLabel => 'Sessions per week (0–14)';

  @override
  String get onboardingCardioDurationLabel => 'Avg. duration per session (min)';

  @override
  String get onboardingWalkingCardTitle => 'Walking';

  @override
  String get onboardingWalkingFrequencyLabel => 'Walking days per week (0–7)';

  @override
  String get onboardingWalkingDurationLabel => 'Avg. minutes per walking day';

  @override
  String get onboardingOtherSportsCardTitle => 'Other Sports';

  @override
  String get onboardingOtherSportsAddAction => 'Add Sport';

  @override
  String get onboardingOtherSportsCustomLabelField => 'Sport Name';

  @override
  String get onboardingOtherSportsSessionsLabel => 'Sessions per week (1–14)';

  @override
  String get onboardingOtherSportsMinutesLabel => 'Minutes per session';

  @override
  String get onboardingErrorOtherSportsInvalid =>
      'Please enter a valid unique sport name and duration for all added sports.';

  @override
  String get sportSwimming => 'Swimming';

  @override
  String get sportFootball => 'Football / Soccer';

  @override
  String get sportBasketball => 'Basketball';

  @override
  String get sportVolleyball => 'Volleyball';

  @override
  String get sportTennis => 'Tennis';

  @override
  String get sportBadminton => 'Badminton';

  @override
  String get sportRunning => 'Running';

  @override
  String get sportCyclingOutdoor => 'Outdoor Cycling';

  @override
  String get sportCyclingIndoor => 'Indoor Cycling';

  @override
  String get sportYoga => 'Yoga';

  @override
  String get sportPilates => 'Pilates';

  @override
  String get sportMartialArts => 'Martial Arts';

  @override
  String get sportDance => 'Dance';

  @override
  String get sportHiking => 'Hiking';

  @override
  String get sportOther => 'Other (Custom)';

  @override
  String get kiboChatSubtitle => 'Kibo • Your fitness & nutrition companion';

  @override
  String get kiboChatWelcomeMessage =>
      'Hi! I\'m Kibo, your CALORI companion. Ask me about your confirmed meals, macros, water, daily activities, workouts, weight trend, or calorie target.';

  @override
  String get kiboChatClearedTitle => 'Conversation cleared';

  @override
  String get kiboChatClearedSubtitle =>
      'Start a new conversation below or pick a suggested prompt.';

  @override
  String get kiboChatInputHint => 'Ask Kibo anything about your day...';

  @override
  String get kiboChatSendTooltip => 'Send message';

  @override
  String get kiboChatClearTooltip => 'Clear conversation';

  @override
  String get kiboChatThinking => 'Kibo is thinking...';

  @override
  String get kiboChatRetryAction => 'Retry';

  @override
  String get kiboChatLocalModeBadge => 'Local Offline Companion';

  @override
  String get kiboChatPromptNutrition => 'Summarize my nutrition today';

  @override
  String get kiboChatPromptProtein => 'How much protein do I have left?';

  @override
  String get kiboChatPromptActivity => 'Show my activities today';

  @override
  String get kiboChatPromptWorkout => 'How is my workout going?';
}
