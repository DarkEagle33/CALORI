import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import '../analytics/application/analytics_controller.dart';
import '../onboarding/application/onboarding_controller.dart';
import 'application/activity_controller.dart';
import 'application/health_sync_controller.dart';
import 'domain/activity_models.dart';
import 'presentation/activity_logger_sheet.dart';
import 'presentation/health_sync_summary_card.dart';

/// Screen displaying the user's daily physical activity logs, category breakdown,
/// date navigation, health-sensor step/calorie sync, and entry logging.
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dateKey = ref.read(activityControllerProvider).selectedDateKey;
      _syncHealthIfConnected(dateKey);
    });
  }

  double? _resolveUserWeightKg() {
    final analyticsState = ref.read(analyticsControllerProvider);
    if (analyticsState.weightHistory.measurements.isNotEmpty) {
      return analyticsState.weightHistory.measurements.last.weightKg;
    }
    return ref
        .read(onboardingControllerProvider)
        .completedRecord
        ?.bodyMeasurements
        .currentWeightKg;
  }

  Future<void> _syncHealthIfConnected(String dateKey) async {
    final healthState = ref.read(healthSyncProvider);
    if (!healthState.isConnected) return;
    final isTr = mounted && Localizations.localeOf(context).languageCode == 'tr';
    final ok = await ref.read(healthSyncProvider.notifier).syncDateIfConnected(
          dateKey: dateKey,
          userWeightKg: _resolveUserWeightKg(),
          isTr: isTr,
        );
    if (ok && mounted) {
      await ref
          .read(activityControllerProvider.notifier)
          .loadActivitiesForDate(dateKey);
    }
  }

  Future<void> _connectOrSyncHealth(String dateKey) async {
    final isTr = mounted && Localizations.localeOf(context).languageCode == 'tr';
    final healthState = ref.read(healthSyncProvider);
    final ok = healthState.isConnected
        ? await ref.read(healthSyncProvider.notifier).syncDateIfConnected(
              dateKey: dateKey,
              userWeightKg: _resolveUserWeightKg(),
              isTr: isTr,
            )
        : await ref.read(healthSyncProvider.notifier).connectAndSync(
              dateKey: dateKey,
              userWeightKg: _resolveUserWeightKg(),
              isTr: isTr,
            );
    if (ok && mounted) {
      await ref
          .read(activityControllerProvider.notifier)
          .loadActivitiesForDate(dateKey);
    }
  }

  void _changeDate(String currentDateKey, int dayOffset) {
    final parsed = DateTime.tryParse(currentDateKey) ?? DateTime.now();
    final newDate = parsed.add(Duration(days: dayOffset));
    final newDateKey = newDate.toIso8601String().substring(0, 10);
    ref.read(activityControllerProvider.notifier).selectDate(newDateKey);
    _syncHealthIfConnected(newDateKey);
  }

  Future<void> _pickDate(BuildContext context, String currentDateKey) async {
    final parsed = DateTime.tryParse(currentDateKey) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final key = picked.toIso8601String().substring(0, 10);
      await ref.read(activityControllerProvider.notifier).selectDate(key);
      await _syncHealthIfConnected(key);
    }
  }

  Future<void> _confirmDelete(BuildContext context, DailyActivity activity) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Activity'),
        content: Text('Are you sure you want to delete "${activity.activityLabel}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(activityControllerProvider.notifier).deleteActivity(activity.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activityControllerProvider);
    final healthState = ref.watch(healthSyncProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    final isToday = state.selectedDateKey == todayKey;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Daily Activity'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () async {
              await _syncHealthIfConnected(state.selectedDateKey);
              await ref
                  .read(activityControllerProvider.notifier)
                  .loadActivitiesForDate(state.selectedDateKey);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ActivityLoggerSheet.show(
          context,
          dateKey: state.selectedDateKey,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Activity'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _syncHealthIfConnected(state.selectedDateKey);
          await ref
              .read(activityControllerProvider.notifier)
              .loadActivitiesForDate(state.selectedDateKey);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // 1. Date Navigation Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: tokens?.cardSurface ?? colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: tokens?.borderOutline ?? colorScheme.outline,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => _changeDate(state.selectedDateKey, -1),
                  ),
                  InkWell(
                    onTap: () => _pickDate(context, state.selectedDateKey),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.calendar_today_rounded, size: 16, color: colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            isToday ? 'Today (${state.selectedDateKey})' : state.selectedDateKey,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => _changeDate(state.selectedDateKey, 1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 1.5. Health Sync Steps & Walking Calories Card
            HealthSyncSummaryCard(
              healthState: healthState,
              selectedDateKey: state.selectedDateKey,
              onConnectOrSync: () => _connectOrSyncHealth(state.selectedDateKey),
            ),
            const SizedBox(height: 14),

            // Error message banner
            if (state.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: colorScheme.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.errorMessage!,
                        style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: colorScheme.onErrorContainer,
                      onPressed: () => ref
                          .read(activityControllerProvider.notifier)
                          .loadActivitiesForDate(state.selectedDateKey),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // 2. Day Summary Hero Card with Circular Progress Rings (matching Calorie & Macro style)
            Builder(
              builder: (context) {
                const dailyGoalMinutes = 60;
                final totalMin = state.totalDurationMinutes;
                final heroProgress =
                    (totalMin / dailyGoalMinutes).clamp(0.0, 1.0);
                final remainingMin =
                    (dailyGoalMinutes - totalMin).clamp(0, dailyGoalMinutes);
                final isTr =
                    Localizations.localeOf(context).languageCode == 'tr';

                return PremiumSectionCard(
                  title: isTr
                      ? 'Günlük Hareket Özeti'
                      : 'Daily Movement Overview',
                  subtitle: isTr
                      ? 'Yürüyüş, kardiyo, direnç ve spor sürelerin'
                      : 'Active time across walking, cardio, resistance, and sports',
                  leadingIcon: Icons.bolt_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CaloriRingGauge(
                            key: const ValueKey('activity_hero_ring_gauge'),
                            progress: heroProgress,
                            color: colorScheme.primary,
                            trackColor: tokens?.mutedSurface ??
                                colorScheme.surfaceContainerHighest,
                            size: 96,
                            strokeWidth: 9.5,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$totalMin',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      isTr ? 'dk aktif' : 'minutes active',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTr ? 'Günlük Hedef' : 'Daily Target',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  isTr
                                      ? '$dailyGoalMinutes dk'
                                      : '$dailyGoalMinutes min',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  totalMin >= dailyGoalMinutes
                                      ? (isTr
                                          ? 'Hedef tamamlandı! (${(heroProgress * 100).round()}%)'
                                          : 'Goal reached! (${(heroProgress * 100).round()}%)')
                                      : (isTr
                                          ? 'Hedefe $remainingMin dk kaldı'
                                          : '$remainingMin min left to goal'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: totalMin >= dailyGoalMinutes
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Category Circular Ring Tiles (matching Macro Ring Trio)
                      Row(
                        children: [
                          Expanded(
                            child: _ActivityCategoryRingTile(
                              label: isTr ? 'Yürüyüş' : 'Walking',
                              minutes: state.walkingMinutes,
                              totalGoalMinutes: dailyGoalMinutes,
                              color: colorScheme.primary,
                              isTr: isTr,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActivityCategoryRingTile(
                              label: isTr ? 'Kardiyo' : 'Cardio',
                              minutes: state.cardioMinutes,
                              totalGoalMinutes: dailyGoalMinutes,
                              color: colorScheme.tertiary,
                              isTr: isTr,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActivityCategoryRingTile(
                              label: isTr ? 'Direnç' : 'Resistance',
                              minutes: state.resistanceMinutes,
                              totalGoalMinutes: dailyGoalMinutes,
                              color: colorScheme.secondary,
                              isTr: isTr,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActivityCategoryRingTile(
                              label: isTr ? 'Spor' : 'Sport',
                              minutes: state.sportMinutes,
                              totalGoalMinutes: dailyGoalMinutes,
                              color: Colors.orange.shade700,
                              isTr: isTr,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // 3. Activity Entries List Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Activities (${state.activities.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (state.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // 4. Activity Entries or Empty State
            if (state.activities.isEmpty && !state.isLoading)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                decoration: BoxDecoration(
                  color: tokens?.cardSurface ?? colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: tokens?.borderOutline ?? colorScheme.outline,
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_run_rounded,
                      size: 48,
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No activities logged for this date',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Missing activity records are not assumed rest. Track planned exercises, sports, or walking to keep your activity profile complete.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => ActivityLoggerSheet.show(
                        context,
                        dateKey: state.selectedDateKey,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Log First Activity'),
                    ),
                  ],
                ),
              )
            else
              ...state.activities.map((act) => _ActivityItemCard(
                    activity: act,
                    onEdit: () => ActivityLoggerSheet.show(
                      context,
                      activity: act,
                      dateKey: act.dateKey,
                    ),
                    onDelete: () => _confirmDelete(context, act),
                  )),

            const SizedBox(height: 80), // Fab spacing
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityCategoryRingTile extends StatelessWidget {
  const _ActivityCategoryRingTile({
    required this.label,
    required this.minutes,
    required this.totalGoalMinutes,
    required this.color,
    required this.isTr,
  });

  final String label;
  final int minutes;
  final int totalGoalMinutes;
  final Color color;
  final bool isTr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final progress = totalGoalMinutes > 0
        ? (minutes / totalGoalMinutes).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.65) ??
            colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          CaloriRingGauge(
            progress: progress,
            color: color,
            trackColor: colorScheme.surface,
            size: 38,
            strokeWidth: 4.5,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isTr ? '${minutes}dk' : '${minutes}m',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityItemCard extends StatelessWidget {
  const _ActivityItemCard({
    required this.activity,
    required this.onEdit,
    required this.onDelete,
  });

  final DailyActivity activity;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outline,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Category Icon
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              activity.category.icon,
              color: colorScheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),

          // Label and Category
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.activityLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      activity.category.defaultLabelEn,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (activity.sportCode != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          activity.sportCode!.replaceAll('_', ' '),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Duration Badge
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${activity.durationMinutes} min',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              if (activity.grossEnergyKcal != null) ...[
                const SizedBox(height: 3),
                Text(
                  '${activity.grossEnergyKcal!.toStringAsFixed(0)} kcal',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),

          // Actions
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
            onSelected: (val) {
              if (val == 'edit') onEdit();
              if (val == 'delete') onDelete();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Edit'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18, color: colorScheme.error),
                    const SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: colorScheme.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
