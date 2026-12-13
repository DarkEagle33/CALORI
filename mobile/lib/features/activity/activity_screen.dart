import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/calori_theme_palette.dart';
import '../../core/widgets/premium_section_card.dart';
import 'application/activity_controller.dart';
import 'domain/activity_models.dart';
import 'presentation/activity_logger_sheet.dart';

/// Screen displaying the user's daily physical activity logs, category breakdown,
/// date navigation, and entry logging.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  void _changeDate(WidgetRef ref, String currentDateKey, int dayOffset) {
    final parsed = DateTime.tryParse(currentDateKey) ?? DateTime.now();
    final newDate = parsed.add(Duration(days: dayOffset));
    final newDateKey = newDate.toIso8601String().substring(0, 10);
    ref.read(activityControllerProvider.notifier).selectDate(newDateKey);
  }

  Future<void> _pickDate(BuildContext context, WidgetRef ref, String currentDateKey) async {
    final parsed = DateTime.tryParse(currentDateKey) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final key = picked.toIso8601String().substring(0, 10);
      ref.read(activityControllerProvider.notifier).selectDate(key);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, DailyActivity activity) async {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(activityControllerProvider);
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
            onPressed: () => ref
                .read(activityControllerProvider.notifier)
                .loadActivitiesForDate(state.selectedDateKey),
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
        onRefresh: () => ref
            .read(activityControllerProvider.notifier)
            .loadActivitiesForDate(state.selectedDateKey),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    onPressed: () => _changeDate(ref, state.selectedDateKey, -1),
                  ),
                  InkWell(
                    onTap: () => _pickDate(context, ref, state.selectedDateKey),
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
                    onPressed: () => _changeDate(ref, state.selectedDateKey, 1),
                  ),
                ],
              ),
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

            // 2. Day Summary Hero Card
            PremiumSectionCard(
              title: 'Daily Movement Overview',
              subtitle: 'Active time across walking, cardio, resistance, and sports',
              leadingIcon: Icons.bolt_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${state.totalDurationMinutes}',
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'minutes active',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Breakdown Pills
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _CategoryBadge(
                        label: 'Walking',
                        minutes: state.walkingMinutes,
                        icon: Icons.directions_walk_rounded,
                        color: colorScheme.primary,
                      ),
                      _CategoryBadge(
                        label: 'Cardio',
                        minutes: state.cardioMinutes,
                        icon: Icons.directions_run_rounded,
                        color: colorScheme.tertiary,
                      ),
                      _CategoryBadge(
                        label: 'Resistance',
                        minutes: state.resistanceMinutes,
                        icon: Icons.fitness_center_rounded,
                        color: colorScheme.secondary,
                      ),
                      _CategoryBadge(
                        label: 'Sport',
                        minutes: state.sportMinutes,
                        icon: Icons.sports_basketball_rounded,
                        color: Colors.orange.shade700,
                      ),
                      if (state.otherMinutes > 0)
                        _CategoryBadge(
                          label: 'Other',
                          minutes: state.otherMinutes,
                          icon: Icons.accessibility_new_rounded,
                          color: Colors.teal.shade700,
                        ),
                    ],
                  ),
                ],
              ),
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
                    onDelete: () => _confirmDelete(context, ref, act),
                  )),

            const SizedBox(height: 80), // Fab spacing
          ],
        ),
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({
    required this.label,
    required this.minutes,
    required this.icon,
    required this.color,
  });

  final String label;
  final int minutes;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            '$label: ${minutes}m',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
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
