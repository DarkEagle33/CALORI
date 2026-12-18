import 'package:flutter/material.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../application/health_sync_controller.dart';
import '../domain/health_data_source.dart';

/// Card rendered in [ActivityScreen] displaying synced daily step count,
/// walking/activity calories burned, distance, and platform connection controls.
class HealthSyncSummaryCard extends StatelessWidget {
  const HealthSyncSummaryCard({
    super.key,
    required this.healthState,
    required this.selectedDateKey,
    required this.onConnectOrSync,
    this.dailyStepGoal = 10000,
  });

  final HealthSyncState healthState;
  final String selectedDateKey;
  final VoidCallback onConnectOrSync;
  final int dailyStepGoal;

  String _formatSteps(int steps) {
    final s = steps.toString();
    if (s.length <= 3) return s;
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final remaining = s.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  String? _formatLastSyncTime(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return null;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    final platformName = healthState.localizedPlatformSourceName(isTr: isTr);
    final snapshot = healthState.snapshotForDate(selectedDateKey);

    return PremiumSectionCard(
      key: const ValueKey('health_sync_summary_card'),
      title: isTr ? 'Adım & Yürüyüş Kalorisi' : 'Steps & Walking Calories',
      subtitle: healthState.isConnected
          ? _buildConnectedSubtitle(
              platformName: platformName,
              snapshot: snapshot,
              isTr: isTr,
            )
          : (isTr
              ? '$platformName ile günlük adım ve yürüyüş kalorini otomatik aktar'
              : 'Automatically sync daily steps and walking calories from $platformName'),
      leadingIcon: Icons.directions_walk_rounded,
      trailing: healthState.isConnected
          ? IconButton(
              key: const ValueKey('health_sync_refresh_button'),
              tooltip: isTr ? 'Şimdi Senkronize Et' : 'Sync Now',
              onPressed: healthState.isSyncing ? null : onConnectOrSync,
              icon: healthState.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.sync_rounded, color: colorScheme.primary),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (healthState.errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      healthState.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!healthState.isConnected)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('health_sync_connect_button'),
                onPressed: healthState.isSyncing ? null : onConnectOrSync,
                icon: healthState.isSyncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.favorite_rounded, size: 18),
                label: Text(
                  isTr
                      ? '$platformName Bağlan'
                      : 'Connect $platformName',
                ),
              ),
            )
          else
            _buildConnectedMetrics(
              context: context,
              theme: theme,
              colorScheme: colorScheme,
              tokens: tokens,
              snapshot: snapshot,
              isTr: isTr,
            ),
        ],
      ),
    );
  }

  String _buildConnectedSubtitle({
    required String platformName,
    required DailyHealthSnapshot? snapshot,
    required bool isTr,
  }) {
    final lastTime = _formatLastSyncTime(
      snapshot?.lastSyncedIso ?? healthState.lastSyncedIso,
    );
    if (lastTime == null) return platformName;
    return isTr
        ? '$platformName • Son senkron $lastTime'
        : '$platformName • Synced at $lastTime';
  }

  Widget _buildConnectedMetrics({
    required BuildContext context,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required CaloriThemeTokens? tokens,
    required DailyHealthSnapshot? snapshot,
    required bool isTr,
  }) {
    final steps = snapshot?.steps ?? 0;
    final kcal = snapshot?.caloriesKcal ?? 0.0;
    final distanceKm = snapshot?.distanceKm ?? 0.0;
    final isEstimated = snapshot?.isCalorieEstimated ?? false;
    final stepProgress = (steps / dailyStepGoal).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricPill(
                key: const ValueKey('health_sync_steps_metric'),
                icon: Icons.directions_walk_rounded,
                iconColor: colorScheme.primary,
                label: isTr ? 'Adım Sayısı' : 'Steps',
                value: _formatSteps(steps),
                caption: isTr
                    ? 'Hedef: ${_formatSteps(dailyStepGoal)}'
                    : 'Goal: ${_formatSteps(dailyStepGoal)}',
                tokens: tokens,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricPill(
                key: const ValueKey('health_sync_calories_metric'),
                icon: Icons.local_fire_department_rounded,
                iconColor: Colors.deepOrange.shade600,
                label: isTr ? 'Yakılan Kalori' : 'Calories Burned',
                value: '${kcal.round()} kcal',
                caption: distanceKm > 0
                    ? '${distanceKm.toStringAsFixed(1)} km${isEstimated ? (isTr ? ' • tahmini' : ' • est.') : ''}'
                    : (isEstimated
                        ? (isTr ? 'Adım bazlı tahmini' : 'Estimated from steps')
                        : (isTr ? 'Yürüyüş & aktivite' : 'Walking & active')),
                tokens: tokens,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: stepProgress,
            minHeight: 7,
            backgroundColor:
                tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.caption,
    required this.tokens,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String caption;
  final CaloriThemeTokens? tokens;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.65) ??
            colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
