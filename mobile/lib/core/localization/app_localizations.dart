import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'localization/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// The title of the CALORI mobile application
  ///
  /// In en, this message translates to:
  /// **'CALORI'**
  String get appTitle;

  /// Placeholder title on the initial home shell
  ///
  /// In en, this message translates to:
  /// **'CALORI Foundation Ready'**
  String get homePlaceholderTitle;

  /// Placeholder subtitle on the initial home shell
  ///
  /// In en, this message translates to:
  /// **'AI-powered Fitness & Nutrition architecture initialized.'**
  String get homePlaceholderSubtitle;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navNutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition'**
  String get navNutrition;

  /// No description provided for @navWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get navWorkout;

  /// No description provided for @navAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get navAnalytics;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @aiAssistantTitle.
  ///
  /// In en, this message translates to:
  /// **'CALORI AI Assistant'**
  String get aiAssistantTitle;

  /// No description provided for @aiAssistantSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask Kibo & CALORI AI about meals, macros, or recovery'**
  String get aiAssistantSubtitle;

  /// No description provided for @aiAssistantEntryAction.
  ///
  /// In en, this message translates to:
  /// **'Open AI Assistant'**
  String get aiAssistantEntryAction;

  /// No description provided for @aiAssistantPlaceholderBody.
  ///
  /// In en, this message translates to:
  /// **'AI Assistant integration is prepared as a modular entry point. Live LLM provider calls are deferred to the AI integration phase.'**
  String get aiAssistantPlaceholderBody;

  /// No description provided for @themeAmberWarm.
  ///
  /// In en, this message translates to:
  /// **'Amber Warm Premium'**
  String get themeAmberWarm;

  /// No description provided for @themeGreenNatural.
  ///
  /// In en, this message translates to:
  /// **'Green Natural Premium'**
  String get themeGreenNatural;

  /// No description provided for @themeDeepBlue.
  ///
  /// In en, this message translates to:
  /// **'Deep Blue Premium'**
  String get themeDeepBlue;

  /// No description provided for @themeTealTurquoise.
  ///
  /// In en, this message translates to:
  /// **'Teal & Turquoise Premium'**
  String get themeTealTurquoise;

  /// No description provided for @homeDailyCalorieTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Calorie Summary'**
  String get homeDailyCalorieTitle;

  /// No description provided for @homeDailyCalorieSubtitle.
  ///
  /// In en, this message translates to:
  /// **'1,480 / 2,150 kcal • 670 kcal remaining'**
  String get homeDailyCalorieSubtitle;

  /// No description provided for @homeMacroSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Macronutrient Summary'**
  String get homeMacroSummaryTitle;

  /// No description provided for @homeMacroProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get homeMacroProtein;

  /// No description provided for @homeMacroCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get homeMacroCarbs;

  /// No description provided for @homeMacroFat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get homeMacroFat;

  /// No description provided for @homeWaterCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Hydration'**
  String get homeWaterCardTitle;

  /// No description provided for @homeWaterCardValue.
  ///
  /// In en, this message translates to:
  /// **'1.8 / 2.5 L'**
  String get homeWaterCardValue;

  /// No description provided for @homeActivityCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Activity'**
  String get homeActivityCardTitle;

  /// No description provided for @homeActivityCardValue.
  ///
  /// In en, this message translates to:
  /// **'7,840 steps'**
  String get homeActivityCardValue;

  /// No description provided for @homeWorkoutSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Workout Summary'**
  String get homeWorkoutSummaryTitle;

  /// No description provided for @homeWorkoutSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upper Body Hypertrophy • 45 min planned'**
  String get homeWorkoutSummarySubtitle;

  /// No description provided for @homeWeightTrendTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight Trend Preview'**
  String get homeWeightTrendTitle;

  /// No description provided for @homeWeightTrendSubtitle.
  ///
  /// In en, this message translates to:
  /// **'74.2 kg • -0.4 kg over 7 days (Mock)'**
  String get homeWeightTrendSubtitle;

  /// No description provided for @homeAdaptiveCalorieTitle.
  ///
  /// In en, this message translates to:
  /// **'Adaptive Calorie System'**
  String get homeAdaptiveCalorieTitle;

  /// No description provided for @homeAdaptiveCalorieSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Estimated TDEE: 2,420 kcal • Target dynamically balanced'**
  String get homeAdaptiveCalorieSubtitle;

  /// No description provided for @nutritionOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Meal Overview'**
  String get nutritionOverviewTitle;

  /// No description provided for @nutritionOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'3 of 4 meals logged • 1,480 kcal recorded (Mock)'**
  String get nutritionOverviewSubtitle;

  /// No description provided for @nutritionCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Meal Categories'**
  String get nutritionCategoriesTitle;

  /// No description provided for @nutritionMealBreakfast.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get nutritionMealBreakfast;

  /// No description provided for @nutritionMealLunch.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get nutritionMealLunch;

  /// No description provided for @nutritionMealDinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get nutritionMealDinner;

  /// No description provided for @nutritionMealSnacks.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get nutritionMealSnacks;

  /// No description provided for @nutritionLogFoodAction.
  ///
  /// In en, this message translates to:
  /// **'Log Food Item'**
  String get nutritionLogFoodAction;

  /// No description provided for @nutritionCameraTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera & Photo Meal Analysis'**
  String get nutritionCameraTitle;

  /// No description provided for @nutritionCameraSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Snap a meal photo for instant portion & macro estimation (Placeholder)'**
  String get nutritionCameraSubtitle;

  /// No description provided for @workoutSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Workout Overview'**
  String get workoutSummaryTitle;

  /// No description provided for @workoutSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'4 sessions completed this week • Recovery optimal'**
  String get workoutSummarySubtitle;

  /// No description provided for @workoutStartAction.
  ///
  /// In en, this message translates to:
  /// **'Start Workout Session'**
  String get workoutStartAction;

  /// No description provided for @workoutExercisesTitle.
  ///
  /// In en, this message translates to:
  /// **'Planned Exercises (Placeholder)'**
  String get workoutExercisesTitle;

  /// No description provided for @workoutExercise1.
  ///
  /// In en, this message translates to:
  /// **'Incline Dumbbell Press • 4 x 10'**
  String get workoutExercise1;

  /// No description provided for @workoutExercise2.
  ///
  /// In en, this message translates to:
  /// **'Seated Cable Row • 4 x 12'**
  String get workoutExercise2;

  /// No description provided for @workoutExercise3.
  ///
  /// In en, this message translates to:
  /// **'Lateral Raise & Core Mobility • 3 x 15'**
  String get workoutExercise3;

  /// No description provided for @analyticsWeightTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight Trend (7-Day Placeholder)'**
  String get analyticsWeightTitle;

  /// No description provided for @analyticsWeightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rolling 7-day average vs raw daily check-ins'**
  String get analyticsWeightSubtitle;

  /// No description provided for @analyticsNutritionTitle.
  ///
  /// In en, this message translates to:
  /// **'Nutrition Consistency Summary'**
  String get analyticsNutritionTitle;

  /// No description provided for @analyticsNutritionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'92% macro adherence • 2,110 kcal weekly average'**
  String get analyticsNutritionSubtitle;

  /// No description provided for @analyticsActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity & Performance'**
  String get analyticsActivityTitle;

  /// No description provided for @analyticsActivitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Training volume +8% • Daily step goal met 6/7 days'**
  String get analyticsActivitySubtitle;

  /// No description provided for @profileUserSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Alex Mercer (Mock Profile)'**
  String get profileUserSummaryTitle;

  /// No description provided for @profileUserSummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Balanced Cut Goal • 14-day consistency streak'**
  String get profileUserSummarySubtitle;

  /// No description provided for @profileGoalsEntry.
  ///
  /// In en, this message translates to:
  /// **'Goals & Body Measurements'**
  String get profileGoalsEntry;

  /// No description provided for @profileGoalsEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Target weight, macro split & body metrics'**
  String get profileGoalsEntrySubtitle;

  /// No description provided for @profileThemeEntry.
  ///
  /// In en, this message translates to:
  /// **'Theme Selection'**
  String get profileThemeEntry;

  /// No description provided for @profileThemeEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch between 4 Balanced Premium palettes'**
  String get profileThemeEntrySubtitle;

  /// No description provided for @profileCompanionEntry.
  ///
  /// In en, this message translates to:
  /// **'Kibo Companion Settings'**
  String get profileCompanionEntry;

  /// No description provided for @profileCompanionEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Preview animation states & interaction preferences'**
  String get profileCompanionEntrySubtitle;

  /// No description provided for @profileAiProviderEntry.
  ///
  /// In en, this message translates to:
  /// **'AI Provider Settings'**
  String get profileAiProviderEntry;

  /// No description provided for @profileAiProviderEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Model routing & assistant preferences (Placeholder)'**
  String get profileAiProviderEntrySubtitle;

  /// No description provided for @kiboName.
  ///
  /// In en, this message translates to:
  /// **'Kibo'**
  String get kiboName;

  /// No description provided for @kiboRoleBadge.
  ///
  /// In en, this message translates to:
  /// **'Red Panda Coach • Rive Slot Ready'**
  String get kiboRoleBadge;

  /// No description provided for @kiboExpandAction.
  ///
  /// In en, this message translates to:
  /// **'Interact'**
  String get kiboExpandAction;

  /// No description provided for @kiboCollapseAction.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get kiboCollapseAction;

  /// No description provided for @kiboMsgHome.
  ///
  /// In en, this message translates to:
  /// **'You\'re right on pace today! Keep your hydration steady this afternoon.'**
  String get kiboMsgHome;

  /// No description provided for @kiboMsgNutrition.
  ///
  /// In en, this message translates to:
  /// **'Logging meals consistently helps the Adaptive Calorie System stay accurate.'**
  String get kiboMsgNutrition;

  /// No description provided for @kiboMsgWorkout.
  ///
  /// In en, this message translates to:
  /// **'Green headband on! Ready for your upper-body session whenever you are.'**
  String get kiboMsgWorkout;

  /// No description provided for @kiboMsgAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Your 7-day rolling weight trend looks smooth and sustainable.'**
  String get kiboMsgAnalytics;

  /// No description provided for @kiboMsgProfile.
  ///
  /// In en, this message translates to:
  /// **'Try switching themes—my forest-green outfit and golden paw stay consistent!'**
  String get kiboMsgProfile;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to CALORI'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Balanced nutrition, adaptive energy insights, and mindful training with Kibo.'**
  String get welcomeSubtitle;

  /// No description provided for @welcomePersonalizationNotice.
  ///
  /// In en, this message translates to:
  /// **'Your onboarding details are used solely to personalize fitness and nutrition guidance. CALORI does not diagnose health conditions or provide medical advice.'**
  String get welcomePersonalizationNotice;

  /// No description provided for @welcomeGetStartedAction.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get welcomeGetStartedAction;

  /// No description provided for @welcomeLoginAction.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get welcomeLoginAction;

  /// No description provided for @welcomeDevPreviewOnboardingAction.
  ///
  /// In en, this message translates to:
  /// **'Preview Onboarding (Dev Mode)'**
  String get welcomeDevPreviewOnboardingAction;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get authEmailLabel;

  /// No description provided for @authEmailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get authEmailHint;

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get authPasswordHint;

  /// No description provided for @authConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get authConfirmPasswordLabel;

  /// No description provided for @authShowPasswordTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get authShowPasswordTooltip;

  /// No description provided for @authHidePasswordTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get authHidePasswordTooltip;

  /// No description provided for @authSignUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Your CALORI Account'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start your personalized fitness and nutrition journey.'**
  String get authSignUpSubtitle;

  /// No description provided for @authSignUpSubmit.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get authSignUpSubmit;

  /// No description provided for @authHaveAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Log In'**
  String get authHaveAccountPrompt;

  /// No description provided for @authLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get authLoginTitle;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to access your profile and adaptive goals.'**
  String get authLoginSubtitle;

  /// No description provided for @authLoginSubmit.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get authLoginSubmit;

  /// No description provided for @authForgotPasswordLink.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get authForgotPasswordLink;

  /// No description provided for @authNeedAccountPrompt.
  ///
  /// In en, this message translates to:
  /// **'Need an account? Sign Up'**
  String get authNeedAccountPrompt;

  /// No description provided for @authForgotTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get authForgotTitle;

  /// No description provided for @authForgotSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address to request a password reset link.'**
  String get authForgotSubtitle;

  /// No description provided for @authForgotSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send Reset Request'**
  String get authForgotSubmit;

  /// No description provided for @authBackToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to Log In'**
  String get authBackToLogin;

  /// No description provided for @authErrorEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get authErrorEmailRequired;

  /// No description provided for @authErrorPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters and include letters and numbers.'**
  String get authErrorPasswordLength;

  /// No description provided for @authErrorPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get authErrorPasswordMismatch;

  /// No description provided for @authSupabaseNotConnectedBanner.
  ///
  /// In en, this message translates to:
  /// **'Supabase Auth is not connected in this build. Live sign-in is disabled; use the explicitly marked Development Mock mode for UI testing.'**
  String get authSupabaseNotConnectedBanner;

  /// No description provided for @authDevSignInAction.
  ///
  /// In en, this message translates to:
  /// **'Continue with Development Mock Account'**
  String get authDevSignInAction;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In en, this message translates to:
  /// **'An account with this email address already exists.'**
  String get authErrorEmailInUse;

  /// No description provided for @authErrorEmailConfirmationRequired.
  ///
  /// In en, this message translates to:
  /// **'Please check your inbox to confirm your email before signing in.'**
  String get authErrorEmailConfirmationRequired;

  /// No description provided for @authErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network error. Please check your internet connection and try again.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorRateLimit.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please wait a moment and try again.'**
  String get authErrorRateLimit;

  /// No description provided for @authErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Please try again.'**
  String get authErrorGeneric;

  /// No description provided for @authResetSuccessBanner.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for this email, password reset instructions have been sent.'**
  String get authResetSuccessBanner;

  /// No description provided for @authEmailConfirmationBanner.
  ///
  /// In en, this message translates to:
  /// **'Registration successful! Please check your email to confirm your account.'**
  String get authEmailConfirmationBanner;

  /// No description provided for @onboardingAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile & Goal Setup'**
  String get onboardingAppBarTitle;

  /// No description provided for @onboardingStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Step 1 of 6 • Personal Information'**
  String get onboardingStep1Title;

  /// No description provided for @onboardingStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Step 2 of 6 • Body Measurements'**
  String get onboardingStep2Title;

  /// No description provided for @onboardingStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Step 3 of 6 • Fitness Goals'**
  String get onboardingStep3Title;

  /// No description provided for @onboardingStep4Title.
  ///
  /// In en, this message translates to:
  /// **'Step 4 of 6 • Activity Level'**
  String get onboardingStep4Title;

  /// No description provided for @onboardingStep5Title.
  ///
  /// In en, this message translates to:
  /// **'Step 5 of 6 • Goal Preferences'**
  String get onboardingStep5Title;

  /// No description provided for @onboardingStep6Title.
  ///
  /// In en, this message translates to:
  /// **'Step 6 of 6 • Review & Confirm'**
  String get onboardingStep6Title;

  /// No description provided for @onboardingDisplayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display Name'**
  String get onboardingDisplayNameLabel;

  /// No description provided for @onboardingBirthYearLabel.
  ///
  /// In en, this message translates to:
  /// **'Birth Year (YYYY)'**
  String get onboardingBirthYearLabel;

  /// No description provided for @onboardingHeightCmLabel.
  ///
  /// In en, this message translates to:
  /// **'Height (cm)'**
  String get onboardingHeightCmLabel;

  /// No description provided for @onboardingEnergyMethodLabel.
  ///
  /// In en, this message translates to:
  /// **'Energy Estimation Method'**
  String get onboardingEnergyMethodLabel;

  /// No description provided for @onboardingMethodWeightBased.
  ///
  /// In en, this message translates to:
  /// **'Standard Weight-Based (Requires Biological Sex)'**
  String get onboardingMethodWeightBased;

  /// No description provided for @onboardingMethodLeanMass.
  ///
  /// In en, this message translates to:
  /// **'Lean Body Mass-Based (Biological Sex Not Required)'**
  String get onboardingMethodLeanMass;

  /// No description provided for @onboardingSexExplanation.
  ///
  /// In en, this message translates to:
  /// **'Biological sex is requested only when using weight-based resting energy equations that apply sex-specific constants.'**
  String get onboardingSexExplanation;

  /// No description provided for @onboardingSexFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get onboardingSexFemale;

  /// No description provided for @onboardingSexMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get onboardingSexMale;

  /// No description provided for @onboardingWeightKgLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Weight (kg)'**
  String get onboardingWeightKgLabel;

  /// No description provided for @onboardingWaistCmLabel.
  ///
  /// In en, this message translates to:
  /// **'Waist Circumference (cm, Optional)'**
  String get onboardingWaistCmLabel;

  /// No description provided for @onboardingHipCmLabel.
  ///
  /// In en, this message translates to:
  /// **'Hip Circumference (cm, Optional)'**
  String get onboardingHipCmLabel;

  /// No description provided for @onboardingNeckCmLabel.
  ///
  /// In en, this message translates to:
  /// **'Neck Circumference (cm, Optional)'**
  String get onboardingNeckCmLabel;

  /// No description provided for @onboardingBodyFatPctLabel.
  ///
  /// In en, this message translates to:
  /// **'Body Fat % (Optional)'**
  String get onboardingBodyFatPctLabel;

  /// No description provided for @onboardingGoalLoseWeight.
  ///
  /// In en, this message translates to:
  /// **'Lose Weight'**
  String get onboardingGoalLoseWeight;

  /// No description provided for @onboardingGoalMaintainWeight.
  ///
  /// In en, this message translates to:
  /// **'Maintain Weight'**
  String get onboardingGoalMaintainWeight;

  /// No description provided for @onboardingGoalGainWeight.
  ///
  /// In en, this message translates to:
  /// **'Gain Weight'**
  String get onboardingGoalGainWeight;

  /// No description provided for @onboardingGoalBuildMuscle.
  ///
  /// In en, this message translates to:
  /// **'Build Muscle'**
  String get onboardingGoalBuildMuscle;

  /// No description provided for @onboardingGoalImproveFitness.
  ///
  /// In en, this message translates to:
  /// **'Improve General Fitness'**
  String get onboardingGoalImproveFitness;

  /// No description provided for @onboardingActivitySedentary.
  ///
  /// In en, this message translates to:
  /// **'Sedentary'**
  String get onboardingActivitySedentary;

  /// No description provided for @onboardingActivitySedentaryDesc.
  ///
  /// In en, this message translates to:
  /// **'Desk job with minimal planned physical activity.'**
  String get onboardingActivitySedentaryDesc;

  /// No description provided for @onboardingActivityLight.
  ///
  /// In en, this message translates to:
  /// **'Lightly Active'**
  String get onboardingActivityLight;

  /// No description provided for @onboardingActivityLightDesc.
  ///
  /// In en, this message translates to:
  /// **'Light walking or gentle exercise 1–3 days per week.'**
  String get onboardingActivityLightDesc;

  /// No description provided for @onboardingActivityModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderately Active'**
  String get onboardingActivityModerate;

  /// No description provided for @onboardingActivityModerateDesc.
  ///
  /// In en, this message translates to:
  /// **'Structured workouts or active movement 3–5 days per week.'**
  String get onboardingActivityModerateDesc;

  /// No description provided for @onboardingActivityVery.
  ///
  /// In en, this message translates to:
  /// **'Very Active'**
  String get onboardingActivityVery;

  /// No description provided for @onboardingActivityVeryDesc.
  ///
  /// In en, this message translates to:
  /// **'High-effort training or sports 6–7 days per week.'**
  String get onboardingActivityVeryDesc;

  /// No description provided for @onboardingActivityExtreme.
  ///
  /// In en, this message translates to:
  /// **'Extremely Active'**
  String get onboardingActivityExtreme;

  /// No description provided for @onboardingActivityExtremeDesc.
  ///
  /// In en, this message translates to:
  /// **'Intense daily training or physically demanding occupation.'**
  String get onboardingActivityExtremeDesc;

  /// No description provided for @onboardingTargetWeightKgLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Weight (kg)'**
  String get onboardingTargetWeightKgLabel;

  /// No description provided for @onboardingTargetWeightOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Weight (kg, Optional for this goal)'**
  String get onboardingTargetWeightOptionalLabel;

  /// No description provided for @onboardingPaceLabel.
  ///
  /// In en, this message translates to:
  /// **'Preferred Pace'**
  String get onboardingPaceLabel;

  /// No description provided for @onboardingPaceGradual.
  ///
  /// In en, this message translates to:
  /// **'Gradual & Sustainable'**
  String get onboardingPaceGradual;

  /// No description provided for @onboardingPaceSteady.
  ///
  /// In en, this message translates to:
  /// **'Balanced & Steady'**
  String get onboardingPaceSteady;

  /// No description provided for @onboardingPaceFocused.
  ///
  /// In en, this message translates to:
  /// **'Focused & Structured'**
  String get onboardingPaceFocused;

  /// No description provided for @onboardingTargetDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Date (YYYY-MM-DD, Optional)'**
  String get onboardingTargetDateLabel;

  /// No description provided for @onboardingSummaryDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This information personalizes your fitness and nutrition experience. CALORI does not automatically prescribe a definitive calorie target or provide medical diagnosis.'**
  String get onboardingSummaryDisclaimer;

  /// No description provided for @onboardingSummaryConfirmCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I confirm these details and understand that CALORI guidance is informational and not medical advice.'**
  String get onboardingSummaryConfirmCheckbox;

  /// No description provided for @onboardingEditSectionAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get onboardingEditSectionAction;

  /// No description provided for @onboardingBackAction.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBackAction;

  /// No description provided for @onboardingNextAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onboardingNextAction;

  /// No description provided for @onboardingCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Complete Onboarding'**
  String get onboardingCompleteAction;

  /// No description provided for @onboardingNotProvided.
  ///
  /// In en, this message translates to:
  /// **'Not provided'**
  String get onboardingNotProvided;

  /// No description provided for @onboardingErrorName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a display name (2–60 characters).'**
  String get onboardingErrorName;

  /// No description provided for @onboardingErrorBirthYear.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid birth year (age 18–100).'**
  String get onboardingErrorBirthYear;

  /// No description provided for @onboardingErrorHeight.
  ///
  /// In en, this message translates to:
  /// **'Enter a realistic height between 100 and 250 cm.'**
  String get onboardingErrorHeight;

  /// No description provided for @onboardingErrorSexRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select biological sex for the weight-based estimation method, or switch to the lean-mass method.'**
  String get onboardingErrorSexRequired;

  /// No description provided for @onboardingErrorWeight.
  ///
  /// In en, this message translates to:
  /// **'Enter a realistic weight between 30 and 300 kg.'**
  String get onboardingErrorWeight;

  /// No description provided for @onboardingErrorOptionalWaist.
  ///
  /// In en, this message translates to:
  /// **'Optional waist measurement must be between 40 and 200 cm.'**
  String get onboardingErrorOptionalWaist;

  /// No description provided for @onboardingErrorOptionalHip.
  ///
  /// In en, this message translates to:
  /// **'Optional hip measurement must be between 50 and 220 cm.'**
  String get onboardingErrorOptionalHip;

  /// No description provided for @onboardingErrorOptionalNeck.
  ///
  /// In en, this message translates to:
  /// **'Optional neck measurement must be between 20 and 70 cm.'**
  String get onboardingErrorOptionalNeck;

  /// No description provided for @onboardingErrorOptionalBodyFat.
  ///
  /// In en, this message translates to:
  /// **'Optional body fat must be between 3% and 65%.'**
  String get onboardingErrorOptionalBodyFat;

  /// No description provided for @onboardingErrorGoalRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select a primary fitness goal.'**
  String get onboardingErrorGoalRequired;

  /// No description provided for @onboardingErrorActivityRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select your baseline activity level.'**
  String get onboardingErrorActivityRequired;

  /// No description provided for @onboardingErrorTargetWeight.
  ///
  /// In en, this message translates to:
  /// **'Enter a realistic target weight between 30 and 300 kg.'**
  String get onboardingErrorTargetWeight;

  /// No description provided for @onboardingErrorTargetDate.
  ///
  /// In en, this message translates to:
  /// **'Optional target date must be in YYYY-MM-DD format and in the future.'**
  String get onboardingErrorTargetDate;

  /// No description provided for @onboardingErrorConfirmRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm the summary notice before completing onboarding.'**
  String get onboardingErrorConfirmRequired;

  /// No description provided for @kiboOnboardingWelcome.
  ///
  /// In en, this message translates to:
  /// **'Hi! I\'m Kibo. Let\'s set up your profile at your own pace.'**
  String get kiboOnboardingWelcome;

  /// No description provided for @kiboOnboardingPersonal.
  ///
  /// In en, this message translates to:
  /// **'We only ask for what helps tailor your experience—metric units (cm, kg) are ready.'**
  String get kiboOnboardingPersonal;

  /// No description provided for @kiboOnboardingGoals.
  ///
  /// In en, this message translates to:
  /// **'Pick the primary goal that feels most sustainable for you right now!'**
  String get kiboOnboardingGoals;

  /// No description provided for @kiboOnboardingSummary.
  ///
  /// In en, this message translates to:
  /// **'Everything looks clear and well-balanced! Confirm whenever you\'re ready.'**
  String get kiboOnboardingSummary;

  /// No description provided for @nutritionDateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get nutritionDateToday;

  /// No description provided for @nutritionDatePrevTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get nutritionDatePrevTooltip;

  /// No description provided for @nutritionDateNextTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nutritionDateNextTooltip;

  /// No description provided for @nutritionDevMockBadge.
  ///
  /// In en, this message translates to:
  /// **'DEV MOCK DATA • LOCAL CATALOG'**
  String get nutritionDevMockBadge;

  /// No description provided for @nutritionCalorieConsumedLabel.
  ///
  /// In en, this message translates to:
  /// **'Consumed'**
  String get nutritionCalorieConsumedLabel;

  /// No description provided for @nutritionCalorieTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Daily Target'**
  String get nutritionCalorieTargetLabel;

  /// No description provided for @nutritionCalorieRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get nutritionCalorieRemainingLabel;

  /// No description provided for @nutritionCalorieOverTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Above Target'**
  String get nutritionCalorieOverTargetLabel;

  /// No description provided for @nutritionNoTargetSetNote.
  ///
  /// In en, this message translates to:
  /// **'No daily calorie target is active yet. Adaptive targets are configured separately—logged intake is tracked without assuming a zero target.'**
  String get nutritionNoTargetSetNote;

  /// No description provided for @nutritionToggleSampleTargetAction.
  ///
  /// In en, this message translates to:
  /// **'Toggle Dev Sample Target (2,100 kcal / 140g Protein)'**
  String get nutritionToggleSampleTargetAction;

  /// No description provided for @nutritionClearSampleTargetAction.
  ///
  /// In en, this message translates to:
  /// **'Clear Dev Sample Target'**
  String get nutritionClearSampleTargetAction;

  /// No description provided for @nutritionMealsLoggedCount.
  ///
  /// In en, this message translates to:
  /// **'{loggedCount} of 4 meal categories have entries'**
  String nutritionMealsLoggedCount(int loggedCount);

  /// No description provided for @nutritionWaterSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Water Intake'**
  String get nutritionWaterSectionTitle;

  /// No description provided for @nutritionWaterSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track daily hydration in milliliters'**
  String get nutritionWaterSectionSubtitle;

  /// No description provided for @nutritionWaterAdd250Action.
  ///
  /// In en, this message translates to:
  /// **'+250 ml'**
  String get nutritionWaterAdd250Action;

  /// No description provided for @nutritionWaterResetAction.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get nutritionWaterResetAction;

  /// No description provided for @nutritionCategoryEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No foods logged in this meal category yet.'**
  String get nutritionCategoryEmptyState;

  /// No description provided for @nutritionSearchSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Food Search & Details'**
  String get nutritionSearchSheetTitle;

  /// No description provided for @nutritionSearchCatalogDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Development Local Food Catalog — Values are per 100g for UI testing and are not a verified clinical database.'**
  String get nutritionSearchCatalogDisclaimer;

  /// No description provided for @nutritionSearchInputHint.
  ///
  /// In en, this message translates to:
  /// **'Search foods by name (e.g., Chicken, Oats, Salmon)...'**
  String get nutritionSearchInputHint;

  /// No description provided for @nutritionSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching foods found in the local development catalog.'**
  String get nutritionSearchNoResults;

  /// No description provided for @nutritionFoodDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Food Details & Portion'**
  String get nutritionFoodDetailTitle;

  /// No description provided for @nutritionDefaultServingLabel.
  ///
  /// In en, this message translates to:
  /// **'Standard serving'**
  String get nutritionDefaultServingLabel;

  /// No description provided for @nutritionPer100gLabel.
  ///
  /// In en, this message translates to:
  /// **'Per 100 g reference'**
  String get nutritionPer100gLabel;

  /// No description provided for @nutritionPortionGramsLabel.
  ///
  /// In en, this message translates to:
  /// **'Portion Size (g)'**
  String get nutritionPortionGramsLabel;

  /// No description provided for @nutritionTargetMealCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Meal Category'**
  String get nutritionTargetMealCategoryLabel;

  /// No description provided for @nutritionCalculatedMacrosTitle.
  ///
  /// In en, this message translates to:
  /// **'Calculated Nutrition for Selected Portion'**
  String get nutritionCalculatedMacrosTitle;

  /// No description provided for @nutritionConfirmAddFoodAction.
  ///
  /// In en, this message translates to:
  /// **'Add to Meal'**
  String get nutritionConfirmAddFoodAction;

  /// No description provided for @nutritionEditMealItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Food Portion & Category'**
  String get nutritionEditMealItemTitle;

  /// No description provided for @nutritionSaveChangesAction.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get nutritionSaveChangesAction;

  /// No description provided for @nutritionDeleteItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete food item'**
  String get nutritionDeleteItemTooltip;

  /// No description provided for @nutritionEditItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit portion or move category'**
  String get nutritionEditItemTooltip;

  /// No description provided for @nutritionAiPhotoCardTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Food Photo Analysis'**
  String get nutritionAiPhotoCardTitle;

  /// No description provided for @nutritionAiPhotoCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Simulate camera or gallery meal analysis with editable portions and explicit confirmation'**
  String get nutritionAiPhotoCardSubtitle;

  /// No description provided for @nutritionAiCameraAction.
  ///
  /// In en, this message translates to:
  /// **'Analyze from Camera (Mock)'**
  String get nutritionAiCameraAction;

  /// No description provided for @nutritionAiGalleryAction.
  ///
  /// In en, this message translates to:
  /// **'Analyze from Gallery (Mock)'**
  String get nutritionAiGalleryAction;

  /// No description provided for @nutritionAiSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Meal Photo Analysis (Dev Mock)'**
  String get nutritionAiSheetTitle;

  /// No description provided for @nutritionAiMockDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Development Mock Estimate — AI estimates are never auto-saved. Review and adjust gram portions before confirming.'**
  String get nutritionAiMockDisclaimer;

  /// No description provided for @nutritionAiImagePreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected Meal Photo Preview (Simulated)'**
  String get nutritionAiImagePreviewLabel;

  /// No description provided for @nutritionAiAnalyzingStatus.
  ///
  /// In en, this message translates to:
  /// **'Kibo & CALORI Vision are analyzing food items and estimating gram portions...'**
  String get nutritionAiAnalyzingStatus;

  /// No description provided for @nutritionAiDetectedFoodsTitle.
  ///
  /// In en, this message translates to:
  /// **'Detected Food Items (Unconfirmed)'**
  String get nutritionAiDetectedFoodsTitle;

  /// No description provided for @nutritionAiConfirmSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Save to Meal Diary'**
  String get nutritionAiConfirmSaveAction;

  /// No description provided for @nutritionAiDiscardAction.
  ///
  /// In en, this message translates to:
  /// **'Discard Estimate'**
  String get nutritionAiDiscardAction;

  /// No description provided for @nutritionAiRetakeAction.
  ///
  /// In en, this message translates to:
  /// **'Retake / Choose Another'**
  String get nutritionAiRetakeAction;

  /// No description provided for @nutritionAiClearImageAction.
  ///
  /// In en, this message translates to:
  /// **'Clear Photo'**
  String get nutritionAiClearImageAction;

  /// No description provided for @nutritionAiImageSanitizedBadge.
  ///
  /// In en, this message translates to:
  /// **'Sanitized JPEG • EXIF stripped'**
  String get nutritionAiImageSanitizedBadge;

  /// No description provided for @nutritionAiImagePreparationStatus.
  ///
  /// In en, this message translates to:
  /// **'Image prepared & sanitized for AI recognition. Backend vision pipeline connection will be enabled in Package 5B.'**
  String get nutritionAiImagePreparationStatus;

  /// No description provided for @nutritionAiPermissionCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission was denied. Please allow camera access in Settings to capture meal photos.'**
  String get nutritionAiPermissionCameraDenied;

  /// No description provided for @nutritionAiPermissionGalleryDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo gallery access was denied. Please allow gallery access in Settings to select meal photos.'**
  String get nutritionAiPermissionGalleryDenied;

  /// No description provided for @nutritionAiImageProcessingError.
  ///
  /// In en, this message translates to:
  /// **'Unable to process selected image. Please try another photo.'**
  String get nutritionAiImageProcessingError;

  /// No description provided for @nutritionErrorInvalidPortion.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid portion greater than 0 g (up to 5,000 g).'**
  String get nutritionErrorInvalidPortion;

  /// No description provided for @nutritionStatusCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Logging Status & Integrity'**
  String get nutritionStatusCardTitle;

  /// No description provided for @nutritionStatusBadgeNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No Records'**
  String get nutritionStatusBadgeNoRecords;

  /// No description provided for @nutritionStatusBadgePartial.
  ///
  /// In en, this message translates to:
  /// **'Logging in Progress'**
  String get nutritionStatusBadgePartial;

  /// No description provided for @nutritionStatusBadgeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Day Completed'**
  String get nutritionStatusBadgeCompleted;

  /// No description provided for @nutritionStatusBadgeConfirmedZero.
  ///
  /// In en, this message translates to:
  /// **'Fasting (0 kcal Confirmed)'**
  String get nutritionStatusBadgeConfirmedZero;

  /// No description provided for @nutritionStatusExplanationNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No meals logged for this date. Days without records are excluded from energy calibration.'**
  String get nutritionStatusExplanationNoRecords;

  /// No description provided for @nutritionStatusExplanationPartial.
  ///
  /// In en, this message translates to:
  /// **'Day is currently open. Log your meals and mark the day completed when finished.'**
  String get nutritionStatusExplanationPartial;

  /// No description provided for @nutritionStatusExplanationCompleted.
  ///
  /// In en, this message translates to:
  /// **'All meals for this day are confirmed. This day is included in energy calibration.'**
  String get nutritionStatusExplanationCompleted;

  /// No description provided for @nutritionStatusExplanationConfirmedZero.
  ///
  /// In en, this message translates to:
  /// **'Zero calorie intake is explicitly confirmed for this date. Fasting days are included in calibration as 0 kcal.'**
  String get nutritionStatusExplanationConfirmedZero;

  /// No description provided for @nutritionCompleteDayAction.
  ///
  /// In en, this message translates to:
  /// **'Complete Day'**
  String get nutritionCompleteDayAction;

  /// No description provided for @nutritionReopenDayAction.
  ///
  /// In en, this message translates to:
  /// **'Reopen Day'**
  String get nutritionReopenDayAction;

  /// No description provided for @nutritionConfirmZeroAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm Fasting (0 kcal)'**
  String get nutritionConfirmZeroAction;

  /// No description provided for @nutritionRevokeZeroAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel Fasting'**
  String get nutritionRevokeZeroAction;

  /// No description provided for @nutritionEmptyDayCannotCompleteError.
  ///
  /// In en, this message translates to:
  /// **'Add at least one meal before completing the day.'**
  String get nutritionEmptyDayCannotCompleteError;

  /// No description provided for @nutritionMealsExistCannotConfirmZeroError.
  ///
  /// In en, this message translates to:
  /// **'Cannot confirm zero intake when meals are already logged.'**
  String get nutritionMealsExistCannotConfirmZeroError;

  /// No description provided for @kiboNutritionPhotoAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'I\'m examining your meal photo and estimating the portion weights right now...'**
  String get kiboNutritionPhotoAnalyzing;

  /// No description provided for @kiboNutritionPhotoCompleted.
  ///
  /// In en, this message translates to:
  /// **'Photo analysis complete! Take a curious look at the detected items and adjust grams before confirming.'**
  String get kiboNutritionPhotoCompleted;

  /// No description provided for @kiboNutritionProteinGoalReached.
  ///
  /// In en, this message translates to:
  /// **'Great consistency! You\'ve reached your daily protein target.'**
  String get kiboNutritionProteinGoalReached;

  /// No description provided for @kiboNutritionOverCalorieTarget.
  ///
  /// In en, this message translates to:
  /// **'This meal brings today\'s intake above your current calorie reference—totally okay! Every data point helps us understand your rhythm.'**
  String get kiboNutritionOverCalorieTarget;

  /// No description provided for @kiboNutritionMealConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Meal confirmed and added to your diary! Your daily totals are updated.'**
  String get kiboNutritionMealConfirmed;

  /// No description provided for @workoutDevMockBadge.
  ///
  /// In en, this message translates to:
  /// **'DEV MOCK WORKOUT DATA • LOCAL STORAGE'**
  String get workoutDevMockBadge;

  /// No description provided for @workoutActiveSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Workout Session'**
  String get workoutActiveSessionTitle;

  /// No description provided for @workoutContinueAction.
  ///
  /// In en, this message translates to:
  /// **'Resume Active Workout'**
  String get workoutContinueAction;

  /// No description provided for @workoutWeeklyOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly Workout Activity'**
  String get workoutWeeklyOverviewTitle;

  /// No description provided for @workoutWeeklyOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deterministic summary of completed sessions (no calorie burn estimation)'**
  String get workoutWeeklyOverviewSubtitle;

  /// No description provided for @workoutMetricSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get workoutMetricSessions;

  /// No description provided for @workoutMetricDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get workoutMetricDuration;

  /// No description provided for @workoutMetricCompletedSets.
  ///
  /// In en, this message translates to:
  /// **'Completed Sets'**
  String get workoutMetricCompletedSets;

  /// No description provided for @workoutMetricExercises.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get workoutMetricExercises;

  /// No description provided for @workoutMetricTotalVolume.
  ///
  /// In en, this message translates to:
  /// **'Total Volume'**
  String get workoutMetricTotalVolume;

  /// No description provided for @workoutMetricTotalReps.
  ///
  /// In en, this message translates to:
  /// **'Total Reps'**
  String get workoutMetricTotalReps;

  /// No description provided for @workoutTodaySummaryCompleted.
  ///
  /// In en, this message translates to:
  /// **'Today\'s session logged • {setsCount} completed sets • {volumeKg} kg volume'**
  String workoutTodaySummaryCompleted(int setsCount, String volumeKg);

  /// No description provided for @workoutTodaySummaryNone.
  ///
  /// In en, this message translates to:
  /// **'No completed workout recorded for today yet. Start a session whenever you\'re ready.'**
  String get workoutTodaySummaryNone;

  /// No description provided for @workoutHistorySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Workout History'**
  String get workoutHistorySectionTitle;

  /// No description provided for @workoutHistorySectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Date-organized log of completed sessions and exercise progression'**
  String get workoutHistorySectionSubtitle;

  /// No description provided for @workoutHistoryEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No workout history recorded yet. Start your first workout session to track sets and volume.'**
  String get workoutHistoryEmptyState;

  /// No description provided for @workoutToggleSampleHistoryAction.
  ///
  /// In en, this message translates to:
  /// **'Restore Dev Sample History'**
  String get workoutToggleSampleHistoryAction;

  /// No description provided for @workoutClearSampleHistoryAction.
  ///
  /// In en, this message translates to:
  /// **'Clear History (Preview Empty State)'**
  String get workoutClearSampleHistoryAction;

  /// No description provided for @workoutBrowseCatalogAction.
  ///
  /// In en, this message translates to:
  /// **'Browse Exercise Catalog'**
  String get workoutBrowseCatalogAction;

  /// No description provided for @workoutPersonalRecordsTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Records (PRs)'**
  String get workoutPersonalRecordsTitle;

  /// No description provided for @workoutPersonalRecordsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Directly recorded max weight & volume vs estimated 1RM'**
  String get workoutPersonalRecordsSubtitle;

  /// No description provided for @workoutPersonalRecordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Complete a set with weight and repetitions to establish your first personal record.'**
  String get workoutPersonalRecordsEmpty;

  /// No description provided for @workoutPrDirectBadge.
  ///
  /// In en, this message translates to:
  /// **'Recorded Max'**
  String get workoutPrDirectBadge;

  /// No description provided for @workoutPrEstimated1RmLabel.
  ///
  /// In en, this message translates to:
  /// **'Est. 1RM'**
  String get workoutPrEstimated1RmLabel;

  /// No description provided for @workoutCatalogSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Exercise Catalog (Dev Local)'**
  String get workoutCatalogSheetTitle;

  /// No description provided for @workoutCatalogDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Development Local Exercise Catalog — Provided for UI testing and not a verified clinical or professional exercise database.'**
  String get workoutCatalogDisclaimer;

  /// No description provided for @workoutCatalogSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search exercises by name (e.g., Bench, Squat, Row)...'**
  String get workoutCatalogSearchHint;

  /// No description provided for @workoutFilterAllMuscleGroups.
  ///
  /// In en, this message translates to:
  /// **'All Muscles'**
  String get workoutFilterAllMuscleGroups;

  /// No description provided for @workoutFilterAllEquipment.
  ///
  /// In en, this message translates to:
  /// **'All Equipment'**
  String get workoutFilterAllEquipment;

  /// No description provided for @workoutCatalogNoResults.
  ///
  /// In en, this message translates to:
  /// **'No exercises match the selected search and filters.'**
  String get workoutCatalogNoResults;

  /// No description provided for @workoutAddExerciseToSessionAction.
  ///
  /// In en, this message translates to:
  /// **'Add to Workout'**
  String get workoutAddExerciseToSessionAction;

  /// No description provided for @workoutActiveLoggerSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Workout Session Logger'**
  String get workoutActiveLoggerSheetTitle;

  /// No description provided for @workoutSessionNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional workout notes (e.g., energy level, tempo focus)...'**
  String get workoutSessionNotesHint;

  /// No description provided for @workoutDurationMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Workout Duration (min)'**
  String get workoutDurationMinutesLabel;

  /// No description provided for @workoutAddExerciseButton.
  ///
  /// In en, this message translates to:
  /// **'Add Exercise'**
  String get workoutAddExerciseButton;

  /// No description provided for @workoutRestBetweenSetsAction.
  ///
  /// In en, this message translates to:
  /// **'Rest Timer / Recover'**
  String get workoutRestBetweenSetsAction;

  /// No description provided for @workoutFinishSessionAction.
  ///
  /// In en, this message translates to:
  /// **'Finish Workout'**
  String get workoutFinishSessionAction;

  /// No description provided for @workoutDiscardSessionAction.
  ///
  /// In en, this message translates to:
  /// **'Discard Workout'**
  String get workoutDiscardSessionAction;

  /// No description provided for @workoutNoExercisesInSession.
  ///
  /// In en, this message translates to:
  /// **'No exercises added yet. Tap \'Add Exercise\' to select from the catalog.'**
  String get workoutNoExercisesInSession;

  /// No description provided for @workoutMoveUpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move exercise up'**
  String get workoutMoveUpTooltip;

  /// No description provided for @workoutMoveDownTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move exercise down'**
  String get workoutMoveDownTooltip;

  /// No description provided for @workoutRemoveExerciseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove exercise'**
  String get workoutRemoveExerciseTooltip;

  /// No description provided for @workoutAddSetAction.
  ///
  /// In en, this message translates to:
  /// **'Add Set'**
  String get workoutAddSetAction;

  /// No description provided for @workoutSetHeader.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get workoutSetHeader;

  /// No description provided for @workoutWeightKgLabel.
  ///
  /// In en, this message translates to:
  /// **'Weight (kg)'**
  String get workoutWeightKgLabel;

  /// No description provided for @workoutRepsLabel.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get workoutRepsLabel;

  /// No description provided for @workoutRpeLabel.
  ///
  /// In en, this message translates to:
  /// **'RPE (1–10)'**
  String get workoutRpeLabel;

  /// No description provided for @workoutSetNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional set note'**
  String get workoutSetNotesHint;

  /// No description provided for @workoutMarkSetCompletedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Toggle set completed'**
  String get workoutMarkSetCompletedTooltip;

  /// No description provided for @workoutEditSetAction.
  ///
  /// In en, this message translates to:
  /// **'Edit Set'**
  String get workoutEditSetAction;

  /// No description provided for @workoutDeleteSetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete set'**
  String get workoutDeleteSetTooltip;

  /// No description provided for @workoutIncompleteSetsNotice.
  ///
  /// In en, this message translates to:
  /// **'Only sets explicitly marked as completed contribute to workout volume, set totals, and personal records.'**
  String get workoutIncompleteSetsNotice;

  /// No description provided for @workoutErrorInvalidSetValues.
  ///
  /// In en, this message translates to:
  /// **'Enter valid weight (0–1,000 kg), repetitions (1–500), and optional RPE (1.0–10.0).'**
  String get workoutErrorInvalidSetValues;

  /// No description provided for @workoutDetailSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Workout Session Details'**
  String get workoutDetailSheetTitle;

  /// No description provided for @workoutComparePerformanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Cross-Session Performance Comparison'**
  String get workoutComparePerformanceTitle;

  /// No description provided for @workoutMuscleChest.
  ///
  /// In en, this message translates to:
  /// **'Chest'**
  String get workoutMuscleChest;

  /// No description provided for @workoutMuscleBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get workoutMuscleBack;

  /// No description provided for @workoutMuscleShoulders.
  ///
  /// In en, this message translates to:
  /// **'Shoulders'**
  String get workoutMuscleShoulders;

  /// No description provided for @workoutMuscleBiceps.
  ///
  /// In en, this message translates to:
  /// **'Biceps'**
  String get workoutMuscleBiceps;

  /// No description provided for @workoutMuscleTriceps.
  ///
  /// In en, this message translates to:
  /// **'Triceps'**
  String get workoutMuscleTriceps;

  /// No description provided for @workoutMuscleLegs.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get workoutMuscleLegs;

  /// No description provided for @workoutMuscleGlutes.
  ///
  /// In en, this message translates to:
  /// **'Glutes'**
  String get workoutMuscleGlutes;

  /// No description provided for @workoutMuscleCore.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get workoutMuscleCore;

  /// No description provided for @workoutMuscleFullBody.
  ///
  /// In en, this message translates to:
  /// **'Full Body'**
  String get workoutMuscleFullBody;

  /// No description provided for @workoutEquipBarbell.
  ///
  /// In en, this message translates to:
  /// **'Barbell'**
  String get workoutEquipBarbell;

  /// No description provided for @workoutEquipDumbbell.
  ///
  /// In en, this message translates to:
  /// **'Dumbbell'**
  String get workoutEquipDumbbell;

  /// No description provided for @workoutEquipCable.
  ///
  /// In en, this message translates to:
  /// **'Cable'**
  String get workoutEquipCable;

  /// No description provided for @workoutEquipMachine.
  ///
  /// In en, this message translates to:
  /// **'Machine'**
  String get workoutEquipMachine;

  /// No description provided for @workoutEquipKettlebell.
  ///
  /// In en, this message translates to:
  /// **'Kettlebell'**
  String get workoutEquipKettlebell;

  /// No description provided for @workoutEquipBodyweight.
  ///
  /// In en, this message translates to:
  /// **'Bodyweight'**
  String get workoutEquipBodyweight;

  /// No description provided for @kiboWorkoutStarted.
  ///
  /// In en, this message translates to:
  /// **'Headband on! Let\'s focus on clean form and steady breathing this session.'**
  String get kiboWorkoutStarted;

  /// No description provided for @kiboWorkoutSetCompleted.
  ///
  /// In en, this message translates to:
  /// **'Set logged! Great control—take a mindful breath before your next effort.'**
  String get kiboWorkoutSetCompleted;

  /// No description provided for @kiboWorkoutCompleted.
  ///
  /// In en, this message translates to:
  /// **'Workout complete! Every completed set is saved to your training log.'**
  String get kiboWorkoutCompleted;

  /// No description provided for @kiboWorkoutPersonalRecord.
  ///
  /// In en, this message translates to:
  /// **'New Personal Record achieved! Your consistent effort is paying off.'**
  String get kiboWorkoutPersonalRecord;

  /// No description provided for @kiboWorkoutResting.
  ///
  /// In en, this message translates to:
  /// **'Resting between sets helps your muscles recover for the next quality effort.'**
  String get kiboWorkoutResting;

  /// No description provided for @kiboWorkoutDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Session discarded—no problem at all! Listening to your schedule and body always comes first.'**
  String get kiboWorkoutDiscarded;

  /// No description provided for @analyticsDevMockBadge.
  ///
  /// In en, this message translates to:
  /// **'DEV MOCK ANALYTICS • DETERMINISTIC AGGREGATION'**
  String get analyticsDevMockBadge;

  /// No description provided for @analyticsRangeDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily (1D)'**
  String get analyticsRangeDaily;

  /// No description provided for @analyticsRangeWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly (7D)'**
  String get analyticsRangeWeekly;

  /// No description provided for @analyticsRangeMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly (30D)'**
  String get analyticsRangeMonthly;

  /// No description provided for @analyticsLogWeightAction.
  ///
  /// In en, this message translates to:
  /// **'Log Weight'**
  String get analyticsLogWeightAction;

  /// No description provided for @analyticsWeightEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No weight measurements recorded yet. Log your current weight in kg to start tracking.'**
  String get analyticsWeightEmptyState;

  /// No description provided for @analyticsWeightInsufficientTrend.
  ///
  /// In en, this message translates to:
  /// **'At least 3 weight measurements are required to compute a smoothed trend. Short-term day-to-day shifts mostly reflect hydration and digestion.'**
  String get analyticsWeightInsufficientTrend;

  /// No description provided for @analyticsWeightLatestLabel.
  ///
  /// In en, this message translates to:
  /// **'Latest Weight'**
  String get analyticsWeightLatestLabel;

  /// No description provided for @analyticsWeightChangePrevLabel.
  ///
  /// In en, this message translates to:
  /// **'vs Previous'**
  String get analyticsWeightChangePrevLabel;

  /// No description provided for @analyticsWeightWeeklyAvgLabel.
  ///
  /// In en, this message translates to:
  /// **'Weekly Average'**
  String get analyticsWeightWeeklyAvgLabel;

  /// No description provided for @analyticsWeightSmoothedLabel.
  ///
  /// In en, this message translates to:
  /// **'Smoothed Trend'**
  String get analyticsWeightSmoothedLabel;

  /// No description provided for @analyticsWeightRawLabel.
  ///
  /// In en, this message translates to:
  /// **'Raw Check-ins'**
  String get analyticsWeightRawLabel;

  /// No description provided for @analyticsWeightGoalProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Alignment'**
  String get analyticsWeightGoalProgressLabel;

  /// No description provided for @analyticsWeightGoalOnTrack.
  ///
  /// In en, this message translates to:
  /// **'Aligned with your selected goal pace'**
  String get analyticsWeightGoalOnTrack;

  /// No description provided for @analyticsWeightGoalStable.
  ///
  /// In en, this message translates to:
  /// **'Stable within normal daily hydration variance'**
  String get analyticsWeightGoalStable;

  /// No description provided for @analyticsWeightGoalNeedsData.
  ///
  /// In en, this message translates to:
  /// **'More check-ins needed to evaluate goal trend'**
  String get analyticsWeightGoalNeedsData;

  /// No description provided for @analyticsWeightFluctuationNote.
  ///
  /// In en, this message translates to:
  /// **'Note: Day-to-day weight changes reflect water balance, glycogen, and food mass—not exclusively fat loss or muscle gain.'**
  String get analyticsWeightFluctuationNote;

  /// No description provided for @analyticsWeightHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight Measurement Log'**
  String get analyticsWeightHistoryTitle;

  /// No description provided for @analyticsWeightDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Measurement Date (YYYY-MM-DD)'**
  String get analyticsWeightDateLabel;

  /// No description provided for @analyticsWeightInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Body Weight (kg)'**
  String get analyticsWeightInputLabel;

  /// No description provided for @analyticsWeightNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Optional note (e.g., morning check-in, post-travel)...'**
  String get analyticsWeightNotesHint;

  /// No description provided for @analyticsWeightErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a realistic weight (30–300 kg) and valid non-future date (YYYY-MM-DD).'**
  String get analyticsWeightErrorInvalid;

  /// No description provided for @analyticsWeightErrorDuplicate.
  ///
  /// In en, this message translates to:
  /// **'A measurement already exists for this date. Edit the existing entry instead.'**
  String get analyticsWeightErrorDuplicate;

  /// No description provided for @analyticsToggleSampleDataAction.
  ///
  /// In en, this message translates to:
  /// **'Toggle Dev Dataset Mode (Sufficient vs Insufficient)'**
  String get analyticsToggleSampleDataAction;

  /// No description provided for @analyticsEnergyCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Adaptive Energy & Calibration Architecture'**
  String get analyticsEnergyCardTitle;

  /// No description provided for @analyticsEnergyCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Evidence-based analysis • Targets never change without your explicit approval'**
  String get analyticsEnergyCardSubtitle;

  /// No description provided for @analyticsCalibrationProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Calibration Window: {observedDays} / 30 days observed'**
  String analyticsCalibrationProgressLabel(int observedDays);

  /// No description provided for @analyticsEnergyDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Energy expenditure estimates are rough analytical approximations affected by water shifts, logging completeness, and observation length—not direct clinical metabolic measurements. Missing activity days are never treated as zero activity.'**
  String get analyticsEnergyDisclaimer;

  /// No description provided for @analyticsEnergyInsufficientState.
  ///
  /// In en, this message translates to:
  /// **'Insufficient evidence to propose a calorie target adjustment. Continue logging meals and weight check-ins.'**
  String get analyticsEnergyInsufficientState;

  /// No description provided for @analyticsRecommendationPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Proposed Calorie Target Recommendation (Pending Approval)'**
  String get analyticsRecommendationPendingTitle;

  /// No description provided for @analyticsRecommendationApprovedBadge.
  ///
  /// In en, this message translates to:
  /// **'Approved by User'**
  String get analyticsRecommendationApprovedBadge;

  /// No description provided for @analyticsRecommendationRejectedBadge.
  ///
  /// In en, this message translates to:
  /// **'Rejected by User (Target Unchanged)'**
  String get analyticsRecommendationRejectedBadge;

  /// No description provided for @analyticsRecommendationPreviousTarget.
  ///
  /// In en, this message translates to:
  /// **'Previous Target'**
  String get analyticsRecommendationPreviousTarget;

  /// No description provided for @analyticsRecommendationProposedTarget.
  ///
  /// In en, this message translates to:
  /// **'Proposed Target'**
  String get analyticsRecommendationProposedTarget;

  /// No description provided for @analyticsRecommendationEstExpenditure.
  ///
  /// In en, this message translates to:
  /// **'Est. Expenditure'**
  String get analyticsRecommendationEstExpenditure;

  /// No description provided for @analyticsRecommendationConfidence.
  ///
  /// In en, this message translates to:
  /// **'Confidence'**
  String get analyticsRecommendationConfidence;

  /// No description provided for @analyticsRecommendationCompleteness.
  ///
  /// In en, this message translates to:
  /// **'Data Completeness'**
  String get analyticsRecommendationCompleteness;

  /// No description provided for @analyticsRecommendationMethod.
  ///
  /// In en, this message translates to:
  /// **'Method / Version'**
  String get analyticsRecommendationMethod;

  /// No description provided for @analyticsApproveRecommendationAction.
  ///
  /// In en, this message translates to:
  /// **'Approve & Apply Target'**
  String get analyticsApproveRecommendationAction;

  /// No description provided for @analyticsRejectRecommendationAction.
  ///
  /// In en, this message translates to:
  /// **'Reject Recommendation'**
  String get analyticsRejectRecommendationAction;

  /// No description provided for @analyticsNutritionAvgCalories.
  ///
  /// In en, this message translates to:
  /// **'Avg Logged Intake'**
  String get analyticsNutritionAvgCalories;

  /// No description provided for @analyticsNutritionLoggingConsistency.
  ///
  /// In en, this message translates to:
  /// **'Logging Consistency'**
  String get analyticsNutritionLoggingConsistency;

  /// No description provided for @analyticsNutritionLoggedDaysValue.
  ///
  /// In en, this message translates to:
  /// **'{loggedDays} of {totalDays} days logged (missing days are never counted as 0 kcal)'**
  String analyticsNutritionLoggedDaysValue(int loggedDays, int totalDays);

  /// No description provided for @analyticsNutritionEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No confirmed nutrition logs in the selected date range.'**
  String get analyticsNutritionEmptyState;

  /// No description provided for @analyticsWaterTrendTitle.
  ///
  /// In en, this message translates to:
  /// **'Hydration Summary'**
  String get analyticsWaterTrendTitle;

  /// No description provided for @analyticsWorkoutFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Sessions in Range'**
  String get analyticsWorkoutFrequencyLabel;

  /// No description provided for @analyticsWorkoutTotalVolumeLabel.
  ///
  /// In en, this message translates to:
  /// **'Completed Volume'**
  String get analyticsWorkoutTotalVolumeLabel;

  /// No description provided for @analyticsStrengthProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Exercise Strength Progression'**
  String get analyticsStrengthProgressTitle;

  /// No description provided for @analyticsWorkoutEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No completed workouts in the selected date range.'**
  String get analyticsWorkoutEmptyState;

  /// No description provided for @kiboAnalyticsWeightRecorded.
  ///
  /// In en, this message translates to:
  /// **'Weight check-in saved! Remember that daily numbers naturally ebb and flow with hydration.'**
  String get kiboAnalyticsWeightRecorded;

  /// No description provided for @kiboAnalyticsWeeklySummary.
  ///
  /// In en, this message translates to:
  /// **'Your weekly progress summary is ready—let\'s look at the smoothed trend together.'**
  String get kiboAnalyticsWeeklySummary;

  /// No description provided for @kiboAnalyticsWorkoutConsistency.
  ///
  /// In en, this message translates to:
  /// **'Great training consistency this week! Completed sets are building a clear progression curve.'**
  String get kiboAnalyticsWorkoutConsistency;

  /// No description provided for @kiboAnalyticsNutritionIncomplete.
  ///
  /// In en, this message translates to:
  /// **'A few days have partial meal logs—no stress at all! Logging when you can helps refine our energy picture.'**
  String get kiboAnalyticsNutritionIncomplete;

  /// No description provided for @kiboAnalyticsRecommendationAvailable.
  ///
  /// In en, this message translates to:
  /// **'An evidence-based calorie target recommendation is ready for your review. You\'re always in charge of approving or rejecting it!'**
  String get kiboAnalyticsRecommendationAvailable;

  /// No description provided for @kiboAnalyticsInsufficientEvidence.
  ///
  /// In en, this message translates to:
  /// **'We\'re still gathering enough meal and weight data before suggesting any target adjustments—steady and patient!'**
  String get kiboAnalyticsInsufficientEvidence;

  /// No description provided for @profileCompletionLabel.
  ///
  /// In en, this message translates to:
  /// **'Profile Completion: {percent}% ({filled}/{total} fields)'**
  String profileCompletionLabel(int percent, int filled, int total);

  /// No description provided for @profileEditPersonalInfoAction.
  ///
  /// In en, this message translates to:
  /// **'Edit Personal Info'**
  String get profileEditPersonalInfoAction;

  /// No description provided for @profileAgeYearsValue.
  ///
  /// In en, this message translates to:
  /// **'{age} yrs (Born {birthYear})'**
  String profileAgeYearsValue(int age, int birthYear);

  /// No description provided for @profileEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get profileEmailLabel;

  /// No description provided for @profileEmailUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get profileEmailUnavailable;

  /// No description provided for @profileAgeLabel.
  ///
  /// In en, this message translates to:
  /// **'Age / Birth Year'**
  String get profileAgeLabel;

  /// No description provided for @profileLatestWeightSourceNote.
  ///
  /// In en, this message translates to:
  /// **'Synced from latest valid weight check-in'**
  String get profileLatestWeightSourceNote;

  /// No description provided for @profileGoalsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Goals & Energy Preferences'**
  String get profileGoalsSectionTitle;

  /// No description provided for @profileGoalsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Target weight, pace, activity level, and energy calculation method'**
  String get profileGoalsSectionSubtitle;

  /// No description provided for @profileEditGoalsAction.
  ///
  /// In en, this message translates to:
  /// **'Edit Goals'**
  String get profileEditGoalsAction;

  /// No description provided for @profileGoalTargetChangeNotice.
  ///
  /// In en, this message translates to:
  /// **'Updating profile goals refines analytics and progress tracking. It never automatically overwrites your calorie target.'**
  String get profileGoalTargetChangeNotice;

  /// No description provided for @profileMeasurementsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Body Measurements'**
  String get profileMeasurementsSectionTitle;

  /// No description provided for @profileMeasurementsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Canonical metric storage with optional body circumference tracking'**
  String get profileMeasurementsSectionSubtitle;

  /// No description provided for @profileEditMeasurementsAction.
  ///
  /// In en, this message translates to:
  /// **'Edit Measurements'**
  String get profileEditMeasurementsAction;

  /// No description provided for @profileClearOptionalMeasurementsAction.
  ///
  /// In en, this message translates to:
  /// **'Clear Optional Fields'**
  String get profileClearOptionalMeasurementsAction;

  /// No description provided for @profileLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Application Language'**
  String get profileLanguageTitle;

  /// No description provided for @profileLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch between English and Turkish immediately'**
  String get profileLanguageSubtitle;

  /// No description provided for @profileLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get profileLanguageEnglish;

  /// No description provided for @profileLanguageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe (Turkish)'**
  String get profileLanguageTurkish;

  /// No description provided for @profileUnitsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Measurement Units'**
  String get profileUnitsSectionTitle;

  /// No description provided for @profileUnitsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display and input unit system (canonical values are stored in metric)'**
  String get profileUnitsSectionSubtitle;

  /// No description provided for @profileUnitsMetric.
  ///
  /// In en, this message translates to:
  /// **'Metric (kg, cm)'**
  String get profileUnitsMetric;

  /// No description provided for @profileUnitsImperial.
  ///
  /// In en, this message translates to:
  /// **'Imperial (lb, ft/in)'**
  String get profileUnitsImperial;

  /// No description provided for @profileUnitsCanonicalNote.
  ///
  /// In en, this message translates to:
  /// **'Canonical domain data is always stored in metric (kg, cm) to prevent rounding drift across calculations.'**
  String get profileUnitsCanonicalNote;

  /// No description provided for @profileNotificationsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification Preferences'**
  String get profileNotificationsSectionTitle;

  /// No description provided for @profileNotificationsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure local reminder preferences for meals, hydration, and training'**
  String get profileNotificationsSectionSubtitle;

  /// No description provided for @profileNotificationsArchitectureNote.
  ///
  /// In en, this message translates to:
  /// **'Preference storage and UI only: OS push/local notification scheduling will be connected in a future infrastructure task.'**
  String get profileNotificationsArchitectureNote;

  /// No description provided for @profileNotifMeals.
  ///
  /// In en, this message translates to:
  /// **'Meal Logging Reminders'**
  String get profileNotifMeals;

  /// No description provided for @profileNotifWater.
  ///
  /// In en, this message translates to:
  /// **'Water Hydration Reminders'**
  String get profileNotifWater;

  /// No description provided for @profileNotifWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workout Session Reminders'**
  String get profileNotifWorkout;

  /// No description provided for @profileNotifProgress.
  ///
  /// In en, this message translates to:
  /// **'Weekly Progress Summaries'**
  String get profileNotifProgress;

  /// No description provided for @profileNotifKibo.
  ///
  /// In en, this message translates to:
  /// **'Kibo Companion Check-ins'**
  String get profileNotifKibo;

  /// No description provided for @profileKiboPreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Kibo Companion Preferences'**
  String get profileKiboPreferencesTitle;

  /// No description provided for @profileKiboPreferencesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Kibo\'s interaction frequency, personality, and proactive reactions'**
  String get profileKiboPreferencesSubtitle;

  /// No description provided for @profileKiboFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Interaction Frequency'**
  String get profileKiboFrequencyLabel;

  /// No description provided for @profileKiboFreqBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get profileKiboFreqBalanced;

  /// No description provided for @profileKiboFreqMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get profileKiboFreqMinimal;

  /// No description provided for @profileKiboFreqActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get profileKiboFreqActive;

  /// No description provided for @profileKiboPersonalityLabel.
  ///
  /// In en, this message translates to:
  /// **'Communication Personality'**
  String get profileKiboPersonalityLabel;

  /// No description provided for @profileKiboPersonalityFriendly.
  ///
  /// In en, this message translates to:
  /// **'Friendly'**
  String get profileKiboPersonalityFriendly;

  /// No description provided for @profileKiboPersonalityAnalytical.
  ///
  /// In en, this message translates to:
  /// **'Analytical'**
  String get profileKiboPersonalityAnalytical;

  /// No description provided for @profileKiboPersonalityEnergetic.
  ///
  /// In en, this message translates to:
  /// **'Energetic'**
  String get profileKiboPersonalityEnergetic;

  /// No description provided for @profileKiboPersonalitySupportive.
  ///
  /// In en, this message translates to:
  /// **'Supportive'**
  String get profileKiboPersonalitySupportive;

  /// No description provided for @profileKiboProactiveLabel.
  ///
  /// In en, this message translates to:
  /// **'Proactive Contextual Reactions'**
  String get profileKiboProactiveLabel;

  /// No description provided for @profileKiboProactiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow Kibo to react automatically when logging meals, sets, or weight'**
  String get profileKiboProactiveSubtitle;

  /// No description provided for @profileKiboBubbleLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Companion Speech Bubble'**
  String get profileKiboBubbleLabel;

  /// No description provided for @profileKiboStatePreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Animation State Preview'**
  String get profileKiboStatePreviewLabel;

  /// No description provided for @profileAiProviderConfigAction.
  ///
  /// In en, this message translates to:
  /// **'Configure Provider Architecture'**
  String get profileAiProviderConfigAction;

  /// No description provided for @profileAiProviderStatusDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected • Not Configured'**
  String get profileAiProviderStatusDisconnected;

  /// No description provided for @profileAiProviderOpenAi.
  ///
  /// In en, this message translates to:
  /// **'OpenAI (Architecture Slot)'**
  String get profileAiProviderOpenAi;

  /// No description provided for @profileAiProviderGemini.
  ///
  /// In en, this message translates to:
  /// **'Google Gemini (Architecture Slot)'**
  String get profileAiProviderGemini;

  /// No description provided for @profileAiProviderCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom API Provider'**
  String get profileAiProviderCustom;

  /// No description provided for @profileAiProviderBackendNote.
  ///
  /// In en, this message translates to:
  /// **'Security Policy: Production AI API credentials must be managed by the CALORI backend proxy. Plaintext API keys are never stored or logged on client devices.'**
  String get profileAiProviderBackendNote;

  /// No description provided for @profileAiProviderEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Optional Backend Proxy / Custom Endpoint Hint'**
  String get profileAiProviderEndpointLabel;

  /// No description provided for @profileAiProviderNoLiveCallsNote.
  ///
  /// In en, this message translates to:
  /// **'No live external AI API calls or paid billing are active in this build.'**
  String get profileAiProviderNoLiveCallsNote;

  /// No description provided for @profileAccountPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Account & Privacy'**
  String get profileAccountPrivacyTitle;

  /// No description provided for @profileAccountPrivacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Session status, data privacy boundaries, and account actions'**
  String get profileAccountPrivacySubtitle;

  /// No description provided for @profileAccountUserIdLabel.
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get profileAccountUserIdLabel;

  /// No description provided for @profileAccountModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Session Mode'**
  String get profileAccountModeLabel;

  /// No description provided for @profileAccountModeDevMock.
  ///
  /// In en, this message translates to:
  /// **'Development Mock Session (Bypass Active)'**
  String get profileAccountModeDevMock;

  /// No description provided for @profileAccountModeProduction.
  ///
  /// In en, this message translates to:
  /// **'Standard Authenticated Session'**
  String get profileAccountModeProduction;

  /// No description provided for @profilePrivacySummaryText.
  ///
  /// In en, this message translates to:
  /// **'Your nutrition, workout, and body measurement logs are stored locally during development. Missing optional measurements remain null and are never fabricated.'**
  String get profilePrivacySummaryText;

  /// No description provided for @profileDataExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export Personal Data'**
  String get profileDataExportAction;

  /// No description provided for @profileDataExportPlaceholderMsg.
  ///
  /// In en, this message translates to:
  /// **'Your personal data is exported in JSON format.'**
  String get profileDataExportPlaceholderMsg;

  /// No description provided for @profileDeleteAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Delete Account Permanently'**
  String get profileDeleteAccountAction;

  /// No description provided for @profileDeleteAccountPlaceholderMsg.
  ///
  /// In en, this message translates to:
  /// **'Your account and all associated data will be permanently deleted.'**
  String get profileDeleteAccountPlaceholderMsg;

  /// No description provided for @profileSignOutAction.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get profileSignOutAction;

  /// No description provided for @profileSaveSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Changes saved successfully.'**
  String get profileSaveSuccessMsg;

  /// No description provided for @profileLabelHeight.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get profileLabelHeight;

  /// No description provided for @profileLabelWeight.
  ///
  /// In en, this message translates to:
  /// **'Current Weight'**
  String get profileLabelWeight;

  /// No description provided for @profileLabelGoal.
  ///
  /// In en, this message translates to:
  /// **'Primary Goal'**
  String get profileLabelGoal;

  /// No description provided for @profileLabelActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity Level'**
  String get profileLabelActivity;

  /// No description provided for @profileLabelTargetWeight.
  ///
  /// In en, this message translates to:
  /// **'Target Weight'**
  String get profileLabelTargetWeight;

  /// No description provided for @profileLabelTargetDate.
  ///
  /// In en, this message translates to:
  /// **'Target Date'**
  String get profileLabelTargetDate;

  /// No description provided for @profileLabelWaist.
  ///
  /// In en, this message translates to:
  /// **'Waist'**
  String get profileLabelWaist;

  /// No description provided for @profileLabelHip.
  ///
  /// In en, this message translates to:
  /// **'Hip'**
  String get profileLabelHip;

  /// No description provided for @profileLabelNeck.
  ///
  /// In en, this message translates to:
  /// **'Neck'**
  String get profileLabelNeck;

  /// No description provided for @profileLabelBodyFat.
  ///
  /// In en, this message translates to:
  /// **'Body Fat'**
  String get profileLabelBodyFat;

  /// No description provided for @profileLabelSex.
  ///
  /// In en, this message translates to:
  /// **'Biological Sex'**
  String get profileLabelSex;

  /// No description provided for @onboardingWeightLossStrategyLabel.
  ///
  /// In en, this message translates to:
  /// **'Weight Loss Strategy'**
  String get onboardingWeightLossStrategyLabel;

  /// No description provided for @onboardingWeightLossStrategyStandardTitle.
  ///
  /// In en, this message translates to:
  /// **'Standard weight loss'**
  String get onboardingWeightLossStrategyStandardTitle;

  /// No description provided for @onboardingWeightLossStrategyStandardDesc.
  ///
  /// In en, this message translates to:
  /// **'Balanced weight reduction with a sustainable calorie deficit.'**
  String get onboardingWeightLossStrategyStandardDesc;

  /// No description provided for @onboardingWeightLossStrategyMusclePreservationTitle.
  ///
  /// In en, this message translates to:
  /// **'Lose weight while preserving muscle mass'**
  String get onboardingWeightLossStrategyMusclePreservationTitle;

  /// No description provided for @onboardingWeightLossStrategyMusclePreservationDesc.
  ///
  /// In en, this message translates to:
  /// **'Prioritize preserving lean muscle mass while focusing on fat loss.'**
  String get onboardingWeightLossStrategyMusclePreservationDesc;

  /// No description provided for @onboardingSubjectiveActivitySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Overall Perceived Activity Level'**
  String get onboardingSubjectiveActivitySectionTitle;

  /// No description provided for @onboardingSubjectiveActivitySectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How would you describe your overall weekly movement pace?'**
  String get onboardingSubjectiveActivitySectionSubtitle;

  /// No description provided for @onboardingLifestyleSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Lifestyle (Outside Workouts)'**
  String get onboardingLifestyleSectionTitle;

  /// No description provided for @onboardingLifestyleMostlySitting.
  ///
  /// In en, this message translates to:
  /// **'Mostly Sitting'**
  String get onboardingLifestyleMostlySitting;

  /// No description provided for @onboardingLifestyleLightlyActive.
  ///
  /// In en, this message translates to:
  /// **'Lightly Active'**
  String get onboardingLifestyleLightlyActive;

  /// No description provided for @onboardingLifestyleMostlyStanding.
  ///
  /// In en, this message translates to:
  /// **'Mostly Standing'**
  String get onboardingLifestyleMostlyStanding;

  /// No description provided for @onboardingLifestylePhysicallyDemanding.
  ///
  /// In en, this message translates to:
  /// **'Physically Demanding'**
  String get onboardingLifestylePhysicallyDemanding;

  /// No description provided for @onboardingSportsExperienceSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Sports Experience Level'**
  String get onboardingSportsExperienceSectionTitle;

  /// No description provided for @onboardingExperienceBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get onboardingExperienceBeginner;

  /// No description provided for @onboardingExperienceIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get onboardingExperienceIntermediate;

  /// No description provided for @onboardingExperienceAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get onboardingExperienceAdvanced;

  /// No description provided for @onboardingStructuredActivitySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Structured Weekly Activity Profile'**
  String get onboardingStructuredActivitySectionTitle;

  /// No description provided for @onboardingResistanceCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Resistance / Weight Training'**
  String get onboardingResistanceCardTitle;

  /// No description provided for @onboardingResistanceFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Training days per week (0–7)'**
  String get onboardingResistanceFrequencyLabel;

  /// No description provided for @onboardingResistanceDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg. duration per session (min)'**
  String get onboardingResistanceDurationLabel;

  /// No description provided for @onboardingCardioCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Cardio'**
  String get onboardingCardioCardTitle;

  /// No description provided for @onboardingCardioFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Sessions per week (0–14)'**
  String get onboardingCardioFrequencyLabel;

  /// No description provided for @onboardingCardioDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg. duration per session (min)'**
  String get onboardingCardioDurationLabel;

  /// No description provided for @onboardingWalkingCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get onboardingWalkingCardTitle;

  /// No description provided for @onboardingWalkingFrequencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Walking days per week (0–7)'**
  String get onboardingWalkingFrequencyLabel;

  /// No description provided for @onboardingWalkingDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg. minutes per walking day'**
  String get onboardingWalkingDurationLabel;

  /// No description provided for @onboardingOtherSportsCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Other Sports'**
  String get onboardingOtherSportsCardTitle;

  /// No description provided for @onboardingOtherSportsAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add Sport'**
  String get onboardingOtherSportsAddAction;

  /// No description provided for @onboardingOtherSportsCustomLabelField.
  ///
  /// In en, this message translates to:
  /// **'Sport Name'**
  String get onboardingOtherSportsCustomLabelField;

  /// No description provided for @onboardingOtherSportsSessionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Sessions per week (1–14)'**
  String get onboardingOtherSportsSessionsLabel;

  /// No description provided for @onboardingOtherSportsMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Minutes per session'**
  String get onboardingOtherSportsMinutesLabel;

  /// No description provided for @onboardingErrorOtherSportsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid unique sport name and duration for all added sports.'**
  String get onboardingErrorOtherSportsInvalid;

  /// No description provided for @sportSwimming.
  ///
  /// In en, this message translates to:
  /// **'Swimming'**
  String get sportSwimming;

  /// No description provided for @sportFootball.
  ///
  /// In en, this message translates to:
  /// **'Football / Soccer'**
  String get sportFootball;

  /// No description provided for @sportBasketball.
  ///
  /// In en, this message translates to:
  /// **'Basketball'**
  String get sportBasketball;

  /// No description provided for @sportVolleyball.
  ///
  /// In en, this message translates to:
  /// **'Volleyball'**
  String get sportVolleyball;

  /// No description provided for @sportTennis.
  ///
  /// In en, this message translates to:
  /// **'Tennis'**
  String get sportTennis;

  /// No description provided for @sportBadminton.
  ///
  /// In en, this message translates to:
  /// **'Badminton'**
  String get sportBadminton;

  /// No description provided for @sportRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get sportRunning;

  /// No description provided for @sportCyclingOutdoor.
  ///
  /// In en, this message translates to:
  /// **'Outdoor Cycling'**
  String get sportCyclingOutdoor;

  /// No description provided for @sportCyclingIndoor.
  ///
  /// In en, this message translates to:
  /// **'Indoor Cycling'**
  String get sportCyclingIndoor;

  /// No description provided for @sportYoga.
  ///
  /// In en, this message translates to:
  /// **'Yoga'**
  String get sportYoga;

  /// No description provided for @sportPilates.
  ///
  /// In en, this message translates to:
  /// **'Pilates'**
  String get sportPilates;

  /// No description provided for @sportMartialArts.
  ///
  /// In en, this message translates to:
  /// **'Martial Arts'**
  String get sportMartialArts;

  /// No description provided for @sportDance.
  ///
  /// In en, this message translates to:
  /// **'Dance'**
  String get sportDance;

  /// No description provided for @sportHiking.
  ///
  /// In en, this message translates to:
  /// **'Hiking'**
  String get sportHiking;

  /// No description provided for @sportOther.
  ///
  /// In en, this message translates to:
  /// **'Other (Custom)'**
  String get sportOther;

  /// No description provided for @kiboChatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Kibo • Your fitness & nutrition companion'**
  String get kiboChatSubtitle;

  /// No description provided for @kiboChatWelcomeMessage.
  ///
  /// In en, this message translates to:
  /// **'Hi! I\'m Kibo, your CALORI companion. Ask me about your confirmed meals, macros, water, daily activities, workouts, weight trend, or calorie target.'**
  String get kiboChatWelcomeMessage;

  /// No description provided for @kiboChatClearedTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversation cleared'**
  String get kiboChatClearedTitle;

  /// No description provided for @kiboChatClearedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new conversation below or pick a suggested prompt.'**
  String get kiboChatClearedSubtitle;

  /// No description provided for @kiboChatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Ask Kibo anything about your day...'**
  String get kiboChatInputHint;

  /// No description provided for @kiboChatSendTooltip.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get kiboChatSendTooltip;

  /// No description provided for @kiboChatClearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear conversation'**
  String get kiboChatClearTooltip;

  /// No description provided for @kiboChatThinking.
  ///
  /// In en, this message translates to:
  /// **'Kibo is thinking...'**
  String get kiboChatThinking;

  /// No description provided for @kiboChatRetryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get kiboChatRetryAction;

  /// No description provided for @kiboChatLocalModeBadge.
  ///
  /// In en, this message translates to:
  /// **'Local Offline Companion'**
  String get kiboChatLocalModeBadge;

  /// No description provided for @kiboChatPromptNutrition.
  ///
  /// In en, this message translates to:
  /// **'Summarize my nutrition today'**
  String get kiboChatPromptNutrition;

  /// No description provided for @kiboChatPromptProtein.
  ///
  /// In en, this message translates to:
  /// **'How much protein do I have left?'**
  String get kiboChatPromptProtein;

  /// No description provided for @kiboChatPromptActivity.
  ///
  /// In en, this message translates to:
  /// **'Show my activities today'**
  String get kiboChatPromptActivity;

  /// No description provided for @kiboChatPromptWorkout.
  ///
  /// In en, this message translates to:
  /// **'How is my workout going?'**
  String get kiboChatPromptWorkout;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
