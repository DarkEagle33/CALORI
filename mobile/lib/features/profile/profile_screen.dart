import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/app_shell_screen.dart';
import '../../core/config/app_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/network/network_providers.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/calori_theme_palette.dart';
import '../../core/theme/theme_persistence.dart';
import '../../core/widgets/premium_section_card.dart';
import '../analytics/application/analytics_controller.dart';
import '../auth/application/auth_controller.dart';
import '../companion/application/companion_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_companion_banner.dart';
import '../nutrition/application/custom_daily_targets_controller.dart';
import '../nutrition/domain/nutrition_calculator.dart';
import '../nutrition/presentation/custom_daily_targets_sheet.dart';
import '../onboarding/application/onboarding_controller.dart';
import '../onboarding/domain/onboarding_models.dart';
import 'application/profile_settings_controller.dart';
import 'domain/profile_settings_models.dart';
import 'presentation/ai_provider_settings_sheet.dart';
import 'presentation/body_measurements_edit_sheet.dart';
import 'presentation/goals_edit_sheet.dart';
import 'presentation/personal_info_edit_sheet.dart';

/// Complete Profile, Goals & Application Settings screen (Phase 2.3 / Task 06).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _openPersonalInfoEditor(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const PersonalInfoEditSheet(),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileSaveSuccessMsg)),
      );
    }
  }

  Future<void> _openGoalsEditor(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const GoalsEditSheet(),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileSaveSuccessMsg)),
      );
    }
  }

  Future<void> _openMeasurementsEditor(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const BodyMeasurementsEditSheet(),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileSaveSuccessMsg)),
      );
    }
  }

  Future<void> _openAiProviderSheet(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AiProviderSettingsSheet(),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileSaveSuccessMsg)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final authState = ref.watch(authControllerProvider);
    if (!isDevMode && !authState.isAuthenticated) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final activePalette = ref.watch(selectedThemePaletteProvider);
    final paletteController = ref.read(selectedThemePaletteProvider.notifier);

    final companionState = ref.watch(kiboCompanionProvider);
    final companionController = ref.read(kiboCompanionProvider.notifier);

    final completedRecord =
        ref.watch(onboardingControllerProvider).completedRecord;
    final analyticsState = ref.watch(analyticsControllerProvider);
    final customTargetsState = ref.watch(customDailyTargetsProvider);
    final settingsState = ref.watch(profileSettingsControllerProvider);
    final settingsController =
        ref.read(profileSettingsControllerProvider.notifier);

    final unitSystem = settingsState.unitSystem;
    final currentUser = authState.currentUser;

    // Source of current weight: latest valid weight measurement from AnalyticsRepository,
    // falling back to the canonical onboarding record weight when no weight history exists.
    final latestValidWeightKg =
        analyticsState.weightHistory.measurements.isNotEmpty
            ? analyticsState.weightHistory.measurements.last.weightKg
            : completedRecord?.bodyMeasurements.currentWeightKg;

    final completion = ProfileCompletionCalculator.evaluate(
      record: completedRecord,
      user: currentUser,
      latestValidWeightKg: latestValidWeightKg,
    );

    final summaryTitle = completedRecord != null
        ? (isDevMode
            ? '${completedRecord.userProfile.displayName} (${l10n.profileUserSummaryTitle})'
            : completedRecord.userProfile.displayName)
        : (isDevMode
            ? l10n.profileUserSummaryTitle
            : (currentUser?.email ?? l10n.navProfile));

    final formattedCurrentWeight = latestValidWeightKg != null
        ? UnitConverter.formatWeight(latestValidWeightKg, unitSystem)
        : l10n.onboardingNotProvided;

    final summarySubtitle = completedRecord != null
        ? '${completedRecord.fitnessGoalPreferences.primaryGoal.localizedTitle(l10n)} • $formattedCurrentWeight'
        : l10n.profileUserSummarySubtitle;

    final referenceYear = isDevMode ? 2026 : DateTime.now().year;
    final birthYear = completedRecord?.userProfile.birthYear;
    final ageText = birthYear != null
        ? l10n.profileAgeYearsValue(referenceYear - birthYear, birthYear)
        : l10n.onboardingNotProvided;

    final formattedHeight = completedRecord != null
        ? UnitConverter.formatHeight(
            completedRecord.userProfile.heightCm,
            unitSystem,
          )
        : l10n.onboardingNotProvided;

    final body = completedRecord?.bodyMeasurements;
    final goals = completedRecord?.fitnessGoalPreferences;

    return ListView(
      key: const PageStorageKey<String>('shell_tab_profile'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const KiboCompanionBanner(
          screenContext: KiboCompanionContext.profile,
        ),
        const SizedBox(height: 12),

        // 1. Profile Dashboard & Completion Indicator
        PremiumSectionCard(
          leadingIcon: Icons.person_outline_rounded,
          title: summaryTitle,
          subtitle: summarySubtitle,
          trailing: IconButton(
            key: const Key('profile_edit_personal_info_button'),
            tooltip: l10n.profileEditPersonalInfoAction,
            onPressed: completedRecord != null
                ? () => _openPersonalInfoEditor(context, l10n)
                : null,
            icon: Icon(
              Icons.edit_outlined,
              color: colorScheme.primary,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CaloriRingGauge(
                    progress: completion.completionRatio,
                    color: colorScheme.primary,
                    trackColor: colorScheme.surfaceContainerHighest,
                    size: 56,
                    strokeWidth: 6,
                    child: Text(
                      '${completion.completionPercentage}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileCompletionLabel(
                            completion.completionPercentage,
                            completion.filledFieldsCount,
                            completion.totalFieldsCount,
                          ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            key: const Key('profile_completion_progress_bar'),
                            value: completion.completionRatio,
                            minHeight: 7,
                            backgroundColor:
                                colorScheme.surfaceContainerHighest,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ProfileKeyValueRow(
                label: l10n.profileEmailLabel,
                value: currentUser?.email ?? l10n.profileEmailUnavailable,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileAgeLabel,
                value: ageText,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelHeight,
                value: formattedHeight,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelWeight,
                value: formattedCurrentWeight,
              ),
              if (completedRecord != null) ...[
                _ProfileKeyValueRow(
                  label: l10n.profileLabelGoal,
                  value: completedRecord.fitnessGoalPreferences.primaryGoal
                      .localizedTitle(l10n),
                ),
                _ProfileKeyValueRow(
                  label: l10n.profileLabelActivity,
                  value: completedRecord.activityLevel?.localizedTitle(l10n) ??
                      completedRecord.activityProfile.lifestyleActivityLevel
                          .localizedTitle(l10n),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Goals Management Section
        PremiumSectionCard(
          key: const Key('profile_goals_measurements_entry'),
          leadingIcon: Icons.flag_outlined,
          title: l10n.profileGoalsSectionTitle,
          subtitle: l10n.profileGoalsSectionSubtitle,
          onTap: completedRecord != null
              ? () => _openGoalsEditor(context, l10n)
              : null,
          trailing: TextButton.icon(
            key: const Key('profile_edit_goals_button'),
            onPressed: completedRecord != null
                ? () => _openGoalsEditor(context, l10n)
                : null,
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: Text(l10n.profileEditGoalsAction),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileKeyValueRow(
                label: l10n.profileLabelGoal,
                value: goals != null
                    ? goals.primaryGoal.localizedTitle(l10n)
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelTargetWeight,
                value: goals?.targetWeightKg != null
                    ? UnitConverter.formatWeight(
                        goals!.targetWeightKg!,
                        unitSystem,
                      )
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.onboardingPaceLabel,
                value: goals != null
                    ? goals.preferredPace.localizedTitle(l10n)
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelTargetDate,
                value: goals?.targetDateIso ?? l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelActivity,
                value: completedRecord != null
                    ? (completedRecord.activityLevel?.localizedTitle(l10n) ??
                        completedRecord.activityProfile.lifestyleActivityLevel
                            .localizedTitle(l10n))
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.onboardingEnergyMethodLabel,
                value: completedRecord != null
                    ? (completedRecord.userProfile.energyEstimationMethod ==
                            EnergyEstimationMethod.weightBased
                        ? l10n.onboardingMethodWeightBased
                        : l10n.onboardingMethodLeanMass)
                    : l10n.onboardingNotProvided,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.profileGoalTargetChangeNotice,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2B. Custom Daily Calorie & Macro Target Section
        Builder(
          builder: (context) {
            final isTr = Localizations.localeOf(context).languageCode == 'tr';
            final autoTargets = DailyNutritionTargetCalculator.calculateFromProfile(
              record: completedRecord,
              latestWeightKg: latestValidWeightKg,
            );
            final effectiveTargets =
                customTargetsState.resolveEffectiveTargets(autoTargets);
            Future<void> openTargetsSheet() async {
              final saved = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => CustomDailyTargetsSheet(
                  autoCalculatedTargets: autoTargets,
                ),
              );
              if (saved == true && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.profileSaveSuccessMsg)),
                );
              }
            }

            return PremiumSectionCard(
              key: const Key('profile_daily_targets_card'),
              leadingIcon: Icons.local_fire_department_outlined,
              title: isTr
                  ? 'Günlük Kalori & Makro Hedefi'
                  : 'Daily Calorie & Macro Target',
              subtitle: customTargetsState.hasValidCustomValues
                  ? (isTr
                      ? 'Özel manuel hedef aktif'
                      : 'Custom manual target active')
                  : (isTr
                      ? 'Profiline göre otomatik hesaplanıyor'
                      : 'Calculated automatically from your profile'),
              onTap: openTargetsSheet,
              trailing: TextButton.icon(
                key: const Key('profile_edit_daily_targets_button'),
                onPressed: openTargetsSheet,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(isTr ? 'Düzenle' : 'Edit'),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ProfileKeyValueRow(
                    label: isTr ? 'Günlük Kalori' : 'Daily Calories',
                    value: effectiveTargets != null
                        ? '${effectiveTargets.caloriesKcal.toStringAsFixed(0)} kcal'
                        : l10n.onboardingNotProvided,
                  ),
                  _ProfileKeyValueRow(
                    label: isTr ? 'Makrolar (P / K / Y)' : 'Macros (P / C / F)',
                    value: effectiveTargets != null
                        ? '${effectiveTargets.proteinGrams.toStringAsFixed(0)}g / '
                            '${effectiveTargets.carbsGrams.toStringAsFixed(0)}g / '
                            '${effectiveTargets.fatGrams.toStringAsFixed(0)}g'
                        : l10n.onboardingNotProvided,
                  ),
                  _ProfileKeyValueRow(
                    label: isTr ? 'Ekstra Spor / Halı Saha' : 'Extra Activity Day',
                    value: customTargetsState.isActiveDayBoost
                        ? (isTr ? 'Açık (+200 kcal)' : 'On (+200 kcal)')
                        : (isTr ? 'Kapalı (Normal Gün)' : 'Off (Normal Day)'),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 3. Dedicated Body Measurements Section
        PremiumSectionCard(
          leadingIcon: Icons.straighten_rounded,
          title: l10n.profileMeasurementsSectionTitle,
          subtitle: l10n.profileMeasurementsSectionSubtitle,
          trailing: TextButton.icon(
            key: const Key('profile_edit_measurements_button'),
            onPressed: completedRecord != null
                ? () => _openMeasurementsEditor(context, l10n)
                : null,
            icon: const Icon(Icons.edit_note_rounded, size: 18),
            label: Text(l10n.profileEditMeasurementsAction),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileKeyValueRow(
                label: l10n.profileLabelWeight,
                value: formattedCurrentWeight,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  l10n.profileLatestWeightSourceNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelHeight,
                value: formattedHeight,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelWaist,
                value: body?.waistCm != null
                    ? UnitConverter.formatCircumference(
                        body!.waistCm!,
                        unitSystem,
                      )
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelHip,
                value: body?.hipCm != null
                    ? UnitConverter.formatCircumference(
                        body!.hipCm!,
                        unitSystem,
                      )
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelNeck,
                value: body?.neckCm != null
                    ? UnitConverter.formatCircumference(
                        body!.neckCm!,
                        unitSystem,
                      )
                    : l10n.onboardingNotProvided,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileLabelBodyFat,
                value: body?.bodyFatPercentage != null
                    ? '${body!.bodyFatPercentage!.toStringAsFixed(1)} %'
                    : l10n.onboardingNotProvided,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Appearance Settings (4 Theme Palettes + Live Language Selection)
        PremiumSectionCard(
          leadingIcon: Icons.palette_outlined,
          title: l10n.profileThemeEntry,
          subtitle: l10n.profileThemeEntrySubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final palette in CaloriThemePalette.values) ...[
                _ThemePaletteOptionTile(
                  palette: palette,
                  label: palette.localizedName(l10n),
                  isSelected: activePalette == palette,
                  onTap: () => paletteController.selectPalette(palette),
                ),
                if (palette != CaloriThemePalette.values.last)
                  const SizedBox(height: 8),
              ],
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 10),
              Text(
                l10n.profileLanguageTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.profileLanguageSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final lang in SupportedAppLanguage.values)
                    ChoiceChip(
                      key: ValueKey('profile_language_${lang.languageCode}'),
                      label: Text(lang.localizedLabel(l10n)),
                      selected: settingsState.language == lang,
                      onSelected: (_) =>
                          settingsController.selectLanguage(lang),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 5. Measurement Unit Preferences (Metric vs Imperial)
        PremiumSectionCard(
          leadingIcon: Icons.scale_outlined,
          title: l10n.profileUnitsSectionTitle,
          subtitle: l10n.profileUnitsSectionSubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final unit in MeasurementUnitSystem.values)
                    ChoiceChip(
                      key: ValueKey('profile_unit_${unit.storageKey}'),
                      label: Text(unit.localizedLabel(l10n)),
                      selected: unitSystem == unit,
                      onSelected: (_) =>
                          settingsController.selectUnitSystem(unit),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l10n.profileUnitsCanonicalNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 6. Notification Preferences (Storage & UI Only)
        PremiumSectionCard(
          leadingIcon: Icons.notifications_outlined,
          title: l10n.profileNotificationsSectionTitle,
          subtitle: l10n.profileNotificationsSectionSubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NotificationPreferenceRow(
                switchKey: const Key('profile_notif_meals_switch'),
                label: l10n.profileNotifMeals,
                value:
                    settingsState.notificationPreferences.mealRemindersEnabled,
                onChanged: (enabled) =>
                    settingsController.updateNotificationPreferences(
                      settingsState.notificationPreferences.copyWith(
                        mealRemindersEnabled: enabled,
                      ),
                    ),
              ),
              _NotificationPreferenceRow(
                switchKey: const Key('profile_notif_water_switch'),
                label: l10n.profileNotifWater,
                value:
                    settingsState.notificationPreferences.waterRemindersEnabled,
                onChanged: (enabled) =>
                    settingsController.updateNotificationPreferences(
                      settingsState.notificationPreferences.copyWith(
                        waterRemindersEnabled: enabled,
                      ),
                    ),
              ),
              _NotificationPreferenceRow(
                switchKey: const Key('profile_notif_workout_switch'),
                label: l10n.profileNotifWorkout,
                value: settingsState
                    .notificationPreferences
                    .workoutRemindersEnabled,
                onChanged: (enabled) =>
                    settingsController.updateNotificationPreferences(
                      settingsState.notificationPreferences.copyWith(
                        workoutRemindersEnabled: enabled,
                      ),
                    ),
              ),
              _NotificationPreferenceRow(
                switchKey: const Key('profile_notif_progress_switch'),
                label: l10n.profileNotifProgress,
                value: settingsState
                    .notificationPreferences
                    .progressSummariesEnabled,
                onChanged: (enabled) =>
                    settingsController.updateNotificationPreferences(
                      settingsState.notificationPreferences.copyWith(
                        progressSummariesEnabled: enabled,
                      ),
                    ),
              ),
              _NotificationPreferenceRow(
                switchKey: const Key('profile_notif_kibo_switch'),
                label: l10n.profileNotifKibo,
                value: settingsState
                    .notificationPreferences
                    .kiboNotificationsEnabled,
                onChanged: (enabled) =>
                    settingsController.updateNotificationPreferences(
                      settingsState.notificationPreferences.copyWith(
                        kiboNotificationsEnabled: enabled,
                      ),
                    ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.profileNotificationsArchitectureNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 7. Kibo Companion Preferences (Integrated with KiboCompanionController)
        PremiumSectionCard(
          leadingIcon: Icons.pets_outlined,
          title: l10n.profileKiboPreferencesTitle,
          subtitle: l10n.profileKiboPreferencesSubtitle,
          trailing: Switch(
            key: const Key('profile_kibo_bubble_switch'),
            value: companionState.isBubbleVisible,
            activeTrackColor: colorScheme.primary,
            onChanged: (_) => companionController.toggleBubbleVisibility(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.profileKiboFrequencyLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final freq in KiboInteractionFrequency.values)
                    ChoiceChip(
                      key: ValueKey('profile_kibo_freq_${freq.storageKey}'),
                      label: Text(freq.localizedLabel(l10n)),
                      selected:
                          settingsState.kiboPreferences.interactionFrequency ==
                          freq,
                      onSelected: (_) =>
                          settingsController.updateKiboPreferences(
                            settingsState.kiboPreferences.copyWith(
                              interactionFrequency: freq,
                            ),
                          ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.profileKiboPersonalityLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in KiboCommunicationPersonality.values)
                    ChoiceChip(
                      key: ValueKey('profile_kibo_personality_${p.storageKey}'),
                      label: Text(p.localizedLabel(l10n)),
                      selected: settingsState.kiboPreferences.personality == p,
                      onSelected: (_) =>
                          settingsController.updateKiboPreferences(
                            settingsState.kiboPreferences.copyWith(
                              personality: p,
                            ),
                          ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileKiboProactiveLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          l10n.profileKiboProactiveSubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('profile_kibo_proactive_switch'),
                    value:
                        settingsState.kiboPreferences.proactiveReactionsEnabled,
                    activeTrackColor: colorScheme.primary,
                    onChanged: (enabled) =>
                        settingsController.updateKiboPreferences(
                          settingsState.kiboPreferences.copyWith(
                            proactiveReactionsEnabled: enabled,
                          ),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 6),
              Text(
                l10n.profileKiboStatePreviewLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final animState in KiboAnimationState.values)
                    ChoiceChip(
                      key: ValueKey(
                        'profile_kibo_state_${animState.stateMachineKey}',
                      ),
                      label: Text(animState.stateMachineKey),
                      selected: companionState.animationState == animState,
                      onSelected: (_) =>
                          companionController.setAnimationState(animState),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 8. AI Provider Settings — Architecture Only
        PremiumSectionCard(
          leadingIcon: Icons.psychology_outlined,
          title: l10n.profileAiProviderEntry,
          subtitle: l10n.profileAiProviderEntrySubtitle,
          onTap: () => _openAiProviderSheet(context, l10n),
          trailing: TextButton(
            key: const Key('profile_ai_provider_config_button'),
            onPressed: () => _openAiProviderSheet(context, l10n),
            child: Text(l10n.profileAiProviderConfigAction),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileKeyValueRow(
                label: l10n.profileAiProviderEntry,
                value: settingsState.aiProviderSettings.selectedProvider
                    .localizedTitle(l10n),
              ),
              _ProfileKeyValueRow(
                label: 'Status',
                value: l10n.profileAiProviderStatusDisconnected,
              ),
              if (settingsState.aiProviderSettings.customEndpointHint != null)
                _ProfileKeyValueRow(
                  label: l10n.profileAiProviderEndpointLabel,
                  value: settingsState.aiProviderSettings.customEndpointHint!,
                ),
              const SizedBox(height: 6),
              Text(
                l10n.profileAiProviderBackendNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 9. Account & Privacy Section
        PremiumSectionCard(
          leadingIcon: Icons.shield_outlined,
          title: l10n.profileAccountPrivacyTitle,
          subtitle: l10n.profileAccountPrivacySubtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfileKeyValueRow(
                label: l10n.profileEmailLabel,
                value: currentUser?.email ?? l10n.profileEmailUnavailable,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileAccountUserIdLabel,
                value: currentUser?.id ?? l10n.profileEmailUnavailable,
              ),
              _ProfileKeyValueRow(
                label: l10n.profileAccountModeLabel,
                value: (currentUser?.isDevelopmentMockUser ?? false)
                    ? l10n.profileAccountModeDevMock
                    : l10n.profileAccountModeProduction,
              ),
              const SizedBox(height: 8),
              _NotificationPreferenceRow(
                switchKey: const Key('profile_ai_vision_consent_switch'),
                label: l10n.localeName == 'tr'
                    ? 'AI Yemek Tanıma Açık Rızası (KVKK)'
                    : 'AI Food Recognition Consent (KVKK)',
                value: settingsState.aiProviderSettings.aiVisionConsentGranted,
                onChanged: (granted) async {
                  final nextAi = settingsState.aiProviderSettings.copyWith(
                    aiVisionConsentGranted: granted,
                    aiVisionConsentAt:
                        granted ? DateTime.now().toUtc() : null,
                    clearConsentTimestamp: !granted,
                  );
                  await ref
                      .read(profileSettingsControllerProvider.notifier)
                      .updateAiProviderSettings(nextAi);
                },
              ),
              Text(
                l10n.localeName == 'tr'
                    ? 'Yalnızca onay verdiğinizde, EXIF verisi temizlenmiş yemek fotoğrafları analiz için gönderilir. İstediğiniz zaman geri alabilirsiniz.'
                    : 'Only when enabled are EXIF-stripped meal photos processed for AI draft recognition. You may withdraw consent at any time.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.profilePrivacySummaryText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('profile_data_export_button'),
                onPressed: () async {
                  final isTr = l10n.localeName == 'tr';
                  final target = ref.read(repositoryTargetTypeProvider);
                  Map<String, dynamic> exportPayload;
                  try {
                    if (target == RepositoryTargetType.remoteApi) {
                      final resp = await ref
                          .read(caloriApiClientProvider)
                          .get('/profile/export');
                      exportPayload =
                          resp is Map<String, dynamic>
                              ? resp
                              : <String, dynamic>{'data': resp};
                    } else {
                      final onboarding =
                          ref.read(onboardingControllerProvider).completedRecord;
                      final settings = ref.read(profileSettingsControllerProvider);
                      exportPayload = <String, dynamic>{
                        'schema_version': '1.0',
                        'exported_at': DateTime.now().toUtc().toIso8601String(),
                        'mode': 'local_development',
                        'profile': onboarding == null
                            ? null
                            : {
                                'display_name':
                                    onboarding.userProfile.displayName,
                                'birth_year': onboarding.userProfile.birthYear,
                                'height_cm': onboarding.userProfile.heightCm,
                                'current_weight_kg':
                                    onboarding.bodyMeasurements.currentWeightKg,
                                'target_weight_kg':
                                    onboarding
                                        .fitnessGoalPreferences
                                        .targetWeightKg,
                              },
                        'settings': {
                          'language': settings.language.languageCode,
                          'unit_system': settings.unitSystem.storageKey,
                        },
                      };
                    }

                    final formattedJson = const JsonEncoder.withIndent('  ')
                        .convert(exportPayload);

                    String? savedPath;
                    try {
                      final dir = await getApplicationDocumentsDirectory();
                      final stamp = DateTime.now()
                          .toUtc()
                          .toIso8601String()
                          .split('T')
                          .first;
                      final file = File('${dir.path}/calori_export_$stamp.json');
                      await file.writeAsString(formattedJson);
                      savedPath = file.path;
                    } catch (_) {
                      // Non-fatal in test or sandboxed environments.
                    }

                    if (!context.mounted) return;
                    await showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        key: const Key('profile_data_export_dialog'),
                        title: Text(
                          isTr ? 'Veri Dışa Aktarma Hazır' : 'Data Export Ready',
                        ),
                        content: SizedBox(
                          width: double.maxFinite,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (savedPath != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    isTr
                                        ? 'JSON dosyası cihazına kaydedildi.'
                                        : 'JSON file saved to your device.',
                                    style:
                                        Theme.of(dialogContext).textTheme.bodySmall,
                                  ),
                                ),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 240),
                                child: SingleChildScrollView(
                                  child: SelectableText(
                                    formattedJson,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: formattedJson),
                              );
                              if (dialogContext.mounted) {
                                Navigator.of(dialogContext).pop();
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isTr
                                          ? 'JSON verisi panoya kopyalandı.'
                                          : 'JSON data copied to clipboard.',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Text(
                              isTr ? 'Panoya Kopyala' : 'Copy JSON',
                            ),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: Text(isTr ? 'Kapat' : 'Close'),
                          ),
                        ],
                      ),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isTr
                              ? 'Veri dışa aktarılamadı. Lütfen tekrar dene.'
                              : 'Could not export data. Please try again.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(l10n.profileDataExportAction),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('profile_delete_account_button'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.error,
                  side: BorderSide(color: colorScheme.error.withValues(alpha: 0.6)),
                ),
                onPressed: () async {
                  final isTr = l10n.localeName == 'tr';
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      key: const Key('profile_delete_account_dialog'),
                      title: Text(
                        isTr ? 'Hesabı Kalıcı Olarak Sil' : 'Delete Account Permanently',
                      ),
                      content: Text(
                        isTr
                            ? 'Bu işlem profilinizi, ölçümlerinizi, beslenme kayıtlarınızı, antrenman geçmişinizi ve ayarlarınızı kalıcı olarak siler. Bu işlem geri alınamaz.'
                            : 'This action permanently deletes your profile, body measurements, nutrition logs, workout history, and settings. This cannot be undone.',
                      ),
                      actions: [
                        TextButton(
                          key: const Key('profile_delete_cancel_button'),
                          onPressed: () => Navigator.of(dialogContext).pop(false),
                          child: Text(isTr ? 'Vazgeç' : 'Cancel'),
                        ),
                        FilledButton(
                          key: const Key('profile_delete_confirm_button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: colorScheme.error,
                            foregroundColor: colorScheme.onError,
                          ),
                          onPressed: () => Navigator.of(dialogContext).pop(true),
                          child: Text(isTr ? 'Kalıcı Olarak Sil' : 'Delete Permanently'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !context.mounted) return;

                  final target = ref.read(repositoryTargetTypeProvider);
                  if (target == RepositoryTargetType.remoteApi) {
                    try {
                      await ref.read(caloriApiClientProvider).delete(
                        '/profile',
                        body: const {'confirm_deletion': true},
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isTr
                                ? 'Hesap sunucudan silinemedi. Lütfen internet bağlantını kontrol edip tekrar dene.'
                                : 'Could not delete account on server. Please check your connection and try again.',
                          ),
                        ),
                      );
                      return;
                    }
                  }

                  ref.read(selectedShellDestinationProvider.notifier).state =
                      AppShellDestination.home;
                  await ref
                      .read(onboardingControllerProvider.notifier)
                      .clearOnboardingState();
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AppRouter.initialRoute,
                      (route) => false,
                    );
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(l10n.profileDeleteAccountAction),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const Key('profile_sign_out_button'),
                onPressed: () async {
                  ref.read(selectedShellDestinationProvider.notifier).state =
                      AppShellDestination.home;
                  await ref
                      .read(onboardingControllerProvider.notifier)
                      .clearOnboardingState();
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AppRouter.initialRoute,
                      (route) => false,
                    );
                  }
                },
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(l10n.profileSignOutAction),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileKeyValueRow extends StatelessWidget {
  const _ProfileKeyValueRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationPreferenceRow extends StatelessWidget {
  const _NotificationPreferenceRow({
    required this.switchKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            key: switchKey,
            value: value,
            activeTrackColor: colorScheme.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _ThemePaletteOptionTile extends StatelessWidget {
  const _ThemePaletteOptionTile({
    required this.palette,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final CaloriThemePalette palette;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final spec = CaloriPaletteSpec.of(palette);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      key: ValueKey('theme_option_${palette.storageKey}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.55)
              : spec.mutedSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colorScheme.primary : spec.borderOutline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: spec.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: spec.tertiary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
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
