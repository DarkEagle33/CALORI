import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../../activity/application/activity_controller.dart';
import '../../nutrition/application/hydration_settings_controller.dart';
import '../../nutrition/application/nutrition_controller.dart';
import '../../workout/application/workout_controller.dart';
import '../domain/companion_models.dart';
import 'kibo_character_avatar.dart';

/// Compact Sunday / Weekly Coaching Report sheet powered by real user metrics.
class KiboWeeklyReportSheet extends ConsumerWidget {
  const KiboWeeklyReportSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const KiboWeeklyReportSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    final workoutState = ref.watch(workoutControllerProvider);
    final nutritionState = ref.watch(nutritionControllerProvider);
    final hydrationSettings = ref.watch(hydrationSettingsProvider);
    final activityState = ref.watch(activityControllerProvider);

    final weeklySessions = workoutState.weeklySummary.totalSessions;
    final weeklySets = workoutState.weeklySummary.totalCompletedSets;
    final weeklyVolumeKg = workoutState.weeklySummary.totalVolumeKg;
    final waterStreak = hydrationSettings.currentStreakDays(
      nutritionState.selectedDateKey,
    );
    final todayProtein = nutritionState.dailySummary.dailyTotals.proteinGrams;
    final proteinTarget =
        nutritionState.dailySummary.optionalProteinTargetGrams ?? 140.0;
    final todayActivityMin = activityState.totalDurationMinutes;

    // Deterministic weekly coaching score (0..100)
    final workoutPts = (weeklySessions * 12).clamp(0, 40);
    final hydrationPts = (waterStreak * 6).clamp(0, 25);
    final proteinRatio =
        proteinTarget > 0 ? (todayProtein / proteinTarget).clamp(0.0, 1.0) : 0.0;
    final nutritionPts = (proteinRatio * 20).round();
    final activityPts = ((todayActivityMin / 45.0).clamp(0.0, 1.0) * 15).round();
    final totalScore = (workoutPts + hydrationPts + nutritionPts + activityPts)
        .clamp(15, 100);

    final focusTip = weeklySessions < 3
        ? (isTr
            ? 'Gelecek hafta en az 3 antrenman hedefle; kısa 30 dakikalık seanslar bile ritmi korur.'
            : 'Aim for at least 3 workouts next week — even short 30-min sessions build momentum.')
        : (proteinRatio < 0.75
            ? (isTr
                ? 'Antrenman ritmin harika! Gelecek hafta odak: akşam öğünlerine +20 g protein eklemek.'
                : 'Great training rhythm! Next week focus: add +20g protein to your evening meals.')
            : (isTr
                ? 'Harika istikrar! Gelecek hafta ana bileşik hareketlerde +2.5 kg artışı dene.'
                : 'Awesome consistency! Try adding +2.5 kg to your main compound lifts next week.'));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const KiboCharacterSlot(
                  animationState: KiboAnimationState.happy,
                  expression: KiboFacialExpression.cheerful,
                  size: 44,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTr ? 'Kibo Haftalık Rapor' : 'Kibo Weekly Report',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        isTr ? 'Son 7 günün özeti' : 'Last 7 days summary',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  CaloriRingGauge(
                    progress: totalScore / 100.0,
                    color: colorScheme.secondary,
                    trackColor: colorScheme.surface,
                    size: 64,
                    strokeWidth: 7,
                    child: Text(
                      '$totalScore',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTr ? 'Haftalık Tutarlılık Skoru' : 'Weekly Consistency Score',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          focusTip,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _WeeklyStatBox(
                    label: isTr ? 'Antrenman' : 'Workouts',
                    value: '$weeklySessions',
                    sub: '$weeklySets ${isTr ? 'set' : 'sets'}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _WeeklyStatBox(
                    label: isTr ? 'Hacim' : 'Volume',
                    value: '${(weeklyVolumeKg / 1000).toStringAsFixed(1)}t',
                    sub: '${weeklyVolumeKg.toStringAsFixed(0)} kg',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _WeeklyStatBox(
                    label: isTr ? 'Su Serisi' : 'Hydration',
                    value: '$waterStreak ${isTr ? 'gün' : 'd'}',
                    sub: '${todayActivityMin}m ${isTr ? 'aktif' : 'active'}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(isTr ? 'Harika, Devam Et!' : 'Got it, Keep Going!'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyStatBox extends StatelessWidget {
  const _WeeklyStatBox({
    required this.label,
    required this.value,
    required this.sub,
  });

  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: colorScheme.primary,
            ),
          ),
          Text(
            sub,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
