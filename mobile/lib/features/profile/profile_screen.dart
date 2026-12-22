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
import '../activity/application/activity_controller.dart';
import '../activity/application/health_sync_controller.dart';
import '../analytics/application/analytics_controller.dart';
import '../auth/application/auth_controller.dart';
import '../companion/application/companion_controller.dart';
import '../companion/domain/companion_models.dart';
import '../companion/presentation/kibo_weekly_report_sheet.dart';
import '../nutrition/application/custom_daily_targets_controller.dart';
import '../nutrition/domain/nutrition_calculator.dart';
import '../nutrition/presentation/custom_daily_targets_sheet.dart';
import '../onboarding/application/onboarding_controller.dart';
import 'application/profile_settings_controller.dart';
import 'application/user_api_key_controller.dart';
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
    final activeThemeMode = ref.watch(selectedThemeModeProvider);
    final themeModeController = ref.read(selectedThemeModeProvider.notifier);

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

    final formattedHeight = completedRecord != null
        ? UnitConverter.formatHeight(
            completedRecord.userProfile.heightCm,
            unitSystem,
          )
        : l10n.onboardingNotProvided;

    final body = completedRecord?.bodyMeasurements;
    final goals = completedRecord?.fitnessGoalPreferences;
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    final tokens = theme.extension<CaloriThemeTokens>();
    final userKeyState = ref.watch(userApiKeyProvider);
    final healthSyncState = ref.watch(healthSyncProvider);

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

    return ListView(
      key: const PageStorageKey<String>('shell_tab_profile'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // 1. Compact Profile Hero Card (Avatar Ring + Key Stats + Edit)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens?.cardSurface ?? colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: tokens?.borderOutline ?? colorScheme.outlineVariant,
            ),
            boxShadow: [
              BoxShadow(
                color: tokens?.softShadow ?? Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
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
                    size: 54,
                    strokeWidth: 5.5,
                    child: Text(
                      '${completion.completionPercentage}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summaryTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currentUser?.email ?? summarySubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            key: const Key('profile_completion_progress_bar'),
                            value: completion.completionRatio,
                            minHeight: 5,
                            backgroundColor:
                                colorScheme.surfaceContainerHighest,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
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
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _CompactProfileStatPill(
                      label: l10n.profileLabelWeight,
                      value: formattedCurrentWeight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CompactProfileStatPill(
                      label: l10n.profileLabelHeight,
                      value: formattedHeight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CompactProfileStatPill(
                      label: l10n.profileAgeLabel,
                      value: birthYear != null
                          ? '${referenceYear - birthYear}'
                          : '—',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Compact 2x2 Bento Grid (Targets, Goals, Measurements, Personal API Key)
        Row(
          children: [
            Expanded(
              child: _ProfileBentoCard(
                cardKey: const Key('profile_daily_targets_card'),
                buttonKey: const Key('profile_edit_daily_targets_button'),
                icon: Icons.local_fire_department_outlined,
                title: isTr ? 'Günlük Hedef' : 'Daily Target',
                value: effectiveTargets != null
                    ? '${effectiveTargets.caloriesKcal.toStringAsFixed(0)} kcal'
                    : l10n.onboardingNotProvided,
                badge: effectiveTargets != null
                    ? '${effectiveTargets.proteinGrams.toStringAsFixed(0)}P • ${effectiveTargets.carbsGrams.toStringAsFixed(0)}K • ${effectiveTargets.fatGrams.toStringAsFixed(0)}Y'
                    : (isTr ? 'Düzenle' : 'Edit'),
                onTap: openTargetsSheet,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ProfileBentoCard(
                cardKey: const Key('profile_goals_measurements_entry'),
                buttonKey: const Key('profile_edit_goals_button'),
                icon: Icons.flag_outlined,
                title: l10n.profileGoalsSectionTitle,
                value: goals != null
                    ? goals.primaryGoal.localizedTitle(l10n)
                    : l10n.onboardingNotProvided,
                badge: goals?.targetWeightKg != null
                    ? '${isTr ? 'Hedef' : 'Goal'}: ${UnitConverter.formatWeight(goals!.targetWeightKg!, unitSystem)}'
                    : l10n.profileEditGoalsAction,
                onTap: completedRecord != null
                    ? () => _openGoalsEditor(context, l10n)
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ProfileBentoCard(
                buttonKey: const Key('profile_edit_measurements_button'),
                icon: Icons.straighten_rounded,
                title: l10n.profileMeasurementsSectionTitle,
                value: body?.waistCm != null
                    ? '${l10n.profileLabelWaist}: ${UnitConverter.formatCircumference(body!.waistCm!, unitSystem)}'
                    : formattedCurrentWeight,
                badge: body?.bodyFatPercentage != null
                    ? '${l10n.profileLabelBodyFat}: ${body!.bodyFatPercentage!.toStringAsFixed(1)}%'
                    : l10n.profileEditMeasurementsAction,
                onTap: completedRecord != null
                    ? () => _openMeasurementsEditor(context, l10n)
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ProfileBentoCard(
                buttonKey: const Key('profile_ai_provider_config_button'),
                icon: Icons.vpn_key_outlined,
                title: isTr ? 'API Anahtarı' : 'API Key',
                value: userKeyState.hasCustomKey
                    ? (isTr ? 'Kişisel Aktif' : 'Personal Key')
                    : settingsState.aiProviderSettings.selectedProvider
                        .localizedTitle(l10n),
                badge: userKeyState.hasCustomKey
                    ? userKeyState.maskedKey
                    : (isTr ? 'Kendi Key\'ini Ekle' : 'Add Own Key'),
                accentColor: userKeyState.hasCustomKey
                    ? colorScheme.secondary
                    : colorScheme.primary,
                onTap: () => _openAiProviderSheet(context, l10n),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ProfileBentoCard(
                buttonKey: const Key('profile_health_sync_button'),
                icon: Icons.favorite_border_rounded,
                title: isTr ? 'Sağlık Bağlantısı' : 'Health Sync',
                value: healthSyncState.localizedPlatformSourceName(isTr: isTr),
                badge: healthSyncState.isConnected
                    ? (healthSyncState.syncedStepsToday > 0
                        ? '${healthSyncState.syncedStepsToday} ${isTr ? 'adım' : 'steps'} • ${healthSyncState.syncedCaloriesToday.round()} kcal'
                        : (isTr ? 'Bağlı • Senkronize et' : 'Connected • Sync'))
                    : (isTr ? 'Bağlan' : 'Connect'),
                accentColor: healthSyncState.isConnected
                    ? colorScheme.secondary
                    : colorScheme.primary,
                onTap: () async {
                  final todayKey =
                      DateTime.now().toIso8601String().substring(0, 10);
                  final weightKg = ref
                      .read(onboardingControllerProvider)
                      .completedRecord
                      ?.bodyMeasurements
                      .currentWeightKg;

                  if (!healthSyncState.isConnected) {
                    final ok = await ref
                        .read(healthSyncProvider.notifier)
                        .connectAndSync(
                          dateKey: todayKey,
                          userWeightKg: weightKg,
                          isTr: isTr,
                        );
                    if (ok) {
                      await ref
                          .read(activityControllerProvider.notifier)
                          .loadActivitiesForDate(todayKey);
                    }
                    if (!context.mounted) return;
                    final updated = ref.read(healthSyncProvider);
                    final msg = ok
                        ? (isTr
                            ? '${updated.localizedPlatformSourceName(isTr: true)} bağlandı (${updated.syncedStepsToday} adım, ${updated.syncedCaloriesToday.round()} kcal).'
                            : '${updated.localizedPlatformSourceName(isTr: false)} connected (${updated.syncedStepsToday} steps, ${updated.syncedCaloriesToday.round()} kcal).')
                        : (updated.errorMessage ??
                            (isTr
                                ? 'Sağlık bağlantısı kurulamadı.'
                                : 'Could not connect health sync.'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(msg)),
                    );
                    return;
                  }

                  final action = await showDialog<String>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: Text(
                        healthSyncState.localizedPlatformSourceName(isTr: isTr),
                      ),
                      content: Text(
                        isTr
                            ? 'Bugün: ${healthSyncState.syncedStepsToday} adım • ${healthSyncState.syncedCaloriesToday.round()} kcal yakıldı.'
                            : 'Today: ${healthSyncState.syncedStepsToday} steps • ${healthSyncState.syncedCaloriesToday.round()} kcal burned.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop('disconnect'),
                          child: Text(
                            isTr ? 'Bağlantıyı Kes' : 'Disconnect',
                            style: TextStyle(
                              color: Theme.of(dCtx).colorScheme.error,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(),
                          child: Text(isTr ? 'Kapat' : 'Close'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(dCtx).pop('sync'),
                          child: Text(
                            isTr ? 'Şimdi Senkronize Et' : 'Sync Now',
                          ),
                        ),
                      ],
                    ),
                  );

                  if (action == 'disconnect') {
                    await ref.read(healthSyncProvider.notifier).disconnect();
                  } else if (action == 'sync') {
                    final ok = await ref
                        .read(healthSyncProvider.notifier)
                        .syncDateIfConnected(
                          dateKey: todayKey,
                          userWeightKg: weightKg,
                          isTr: isTr,
                        );
                    if (ok) {
                      await ref
                          .read(activityControllerProvider.notifier)
                          .loadActivitiesForDate(todayKey);
                    }
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ProfileBentoCard(
                buttonKey: const Key('profile_weekly_report_button'),
                icon: Icons.insights_rounded,
                title: isTr ? 'Haftalık Rapor' : 'Weekly Report',
                value: isTr ? 'Kibo Özeti' : 'Kibo Digest',
                badge: isTr ? 'Skoru Gör' : 'View Score',
                accentColor: colorScheme.primary,
                onTap: () => KiboWeeklyReportSheet.show(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Appearance, Language & Units (Compact Single Card)
        PremiumSectionCard(
          leadingIcon: Icons.palette_outlined,
          title: isTr ? 'Görünüm, Dil & Birim' : 'Appearance, Language & Units',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Obsidian Dark / Alabaster Light / System mode toggle
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const ValueKey('theme_mode_dark'),
                    label: Text(isTr ? 'Obsidian Koyu' : 'Obsidian Dark'),
                    selected: activeThemeMode == ThemeMode.dark,
                    onSelected: (_) =>
                        themeModeController.selectThemeMode(ThemeMode.dark),
                  ),
                  ChoiceChip(
                    key: const ValueKey('theme_mode_light'),
                    label: Text(isTr ? 'Alabaster Açık' : 'Alabaster Light'),
                    selected: activeThemeMode == ThemeMode.light,
                    onSelected: (_) =>
                        themeModeController.selectThemeMode(ThemeMode.light),
                  ),
                  ChoiceChip(
                    key: const ValueKey('theme_mode_system'),
                    label: Text(isTr ? 'Sistem' : 'System'),
                    selected: activeThemeMode == ThemeMode.system,
                    onSelected: (_) =>
                        themeModeController.selectThemeMode(ThemeMode.system),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Compact 4-palette horizontal swatch row
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final palette in CaloriThemePalette.values)
                    ChoiceChip(
                      key: ValueKey('theme_option_${palette.storageKey}'),
                      avatar: CircleAvatar(
                        radius: 7,
                        backgroundColor: CaloriPaletteSpec.of(palette).primary,
                      ),
                      label: Text(
                        palette.localizedName(l10n),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      selected: activePalette == palette,
                      onSelected: (_) =>
                          paletteController.selectPalette(palette),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Text(
                l10n.profileLanguageTitle,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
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
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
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
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Compact Notifications Card (No verbose architecture note)
        PremiumSectionCard(
          leadingIcon: Icons.notifications_outlined,
          title: l10n.profileNotificationsSectionTitle,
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
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 5. Compact Kibo Preferences (No debug state preview chips)
        PremiumSectionCard(
          leadingIcon: Icons.pets_outlined,
          title: l10n.profileKiboPreferencesTitle,
          trailing: Switch(
            key: const Key('profile_kibo_bubble_switch'),
            value: companionState.isBubbleVisible,
            activeTrackColor: colorScheme.primary,
            onChanged: (_) => companionController.toggleBubbleVisibility(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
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
              _NotificationPreferenceRow(
                switchKey: const Key('profile_kibo_proactive_switch'),
                label: l10n.profileKiboProactiveLabel,
                value: settingsState.kiboPreferences.proactiveReactionsEnabled,
                onChanged: (enabled) =>
                    settingsController.updateKiboPreferences(
                      settingsState.kiboPreferences.copyWith(
                        proactiveReactionsEnabled: enabled,
                      ),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 6. Account & Privacy (Compact)
        PremiumSectionCard(
          leadingIcon: Icons.shield_outlined,
          title: l10n.profileAccountPrivacyTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NotificationPreferenceRow(
                switchKey: const Key('profile_ai_vision_consent_switch'),
                label: isTr
                    ? 'AI Yemek Tanıma İzni (KVKK)'
                    : 'AI Food Recognition Consent',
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
              const SizedBox(height: 8),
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

class _CompactProfileStatPill extends StatelessWidget {
  const _CompactProfileStatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileBentoCard extends StatelessWidget {
  const _ProfileBentoCard({
    this.cardKey,
    this.buttonKey,
    required this.icon,
    required this.title,
    required this.value,
    required this.badge,
    this.accentColor,
    this.onTap,
  });

  final Key? cardKey;
  final Key? buttonKey;
  final IconData icon;
  final String title;
  final String value;
  final String badge;
  final Color? accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final accent = accentColor ?? colorScheme.primary;

    return Container(
      key: cardKey,
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens?.softShadow ?? Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 17, color: accent),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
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
