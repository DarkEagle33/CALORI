import 'package:flutter/material.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../domain/workout_intelligence.dart';
import '../domain/workout_models.dart';
import 'anatomical_muscle_map.dart';

/// Compact 72-hour Muscle Recovery Heatmap card showing per-muscle readiness
/// percentages and an optional 3D V2 anatomical fatigue overlay.
class MuscleRecoveryHeatmapCard extends StatefulWidget {
  const MuscleRecoveryHeatmapCard({
    super.key,
    required this.completedSessions,
    this.activeSession,
    required this.languageCode,
  });

  final List<WorkoutSession> completedSessions;
  final WorkoutSession? activeSession;
  final String languageCode;

  @override
  State<MuscleRecoveryHeatmapCard> createState() =>
      _MuscleRecoveryHeatmapCardState();
}

class _MuscleRecoveryHeatmapCardState extends State<MuscleRecoveryHeatmapCard> {
  bool _showAnatomyMap = false;

  String _muscleLabel(MuscleGroup muscle, bool isTr) {
    return switch (muscle) {
      MuscleGroup.chest => isTr ? 'Göğüs' : 'Chest',
      MuscleGroup.back => isTr ? 'Sırt' : 'Back',
      MuscleGroup.shoulders => isTr ? 'Omuz' : 'Shoulders',
      MuscleGroup.biceps => 'Biceps',
      MuscleGroup.triceps => 'Triceps',
      MuscleGroup.legs => isTr ? 'Bacak' : 'Legs',
      MuscleGroup.glutes => isTr ? 'Kalça' : 'Glutes',
      MuscleGroup.core => isTr ? 'Karın' : 'Core',
      MuscleGroup.fullBody => isTr ? 'Tüm Vücut' : 'Full Body',
      MuscleGroup.cardio => isTr ? 'Kardiyo' : 'Cardio',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = widget.languageCode == 'tr';

    final statuses = WorkoutIntelligence.compute72hRecovery(
      history: widget.completedSessions,
      activeSession: widget.activeSession,
    );

    final fatiguedMuscles = statuses
        .where((s) => s.isFatigued)
        .map((s) => s.muscle)
        .toList(growable: false);
    final recoveringMuscles = statuses
        .where((s) => s.isModerate)
        .map((s) => s.muscle)
        .toList(growable: false);

    return PremiumSectionCard(
      key: const ValueKey('workout_muscle_recovery_card'),
      leadingIcon: Icons.monitor_heart_outlined,
      title: isTr ? 'Kas Toparlanma Durumu' : 'Muscle Recovery',
      trailing: TextButton.icon(
        key: const ValueKey('workout_recovery_toggle_map_button'),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: () => setState(() => _showAnatomyMap = !_showAnatomyMap),
        icon: Icon(
          _showAnatomyMap ? Icons.grid_view_rounded : Icons.accessibility_new_rounded,
          size: 16,
        ),
        label: Text(
          _showAnatomyMap
              ? (isTr ? 'Liste' : 'Grid')
              : (isTr ? '3D Harita' : '3D Map'),
          style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: statuses.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              childAspectRatio: 1.45,
            ),
            itemBuilder: (context, index) {
              final item = statuses[index];
              final Color bg;
              final Color fg;
              if (item.isFatigued) {
                bg = const Color(0xFFFEE2E2);
                fg = const Color(0xFFDC2626);
              } else if (item.isModerate) {
                bg = const Color(0xFFFEF3C7);
                fg = const Color(0xFFD97706);
              } else {
                bg = const Color(0xFFE4F3EF);
                fg = const Color(0xFF1E7E6C);
              }
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: fg.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _muscleLabel(item.muscle, isTr),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '%${item.recoveryPercent}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (_showAnatomyMap) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnatomicalMuscleMap(
                primaryMuscles: fatiguedMuscles,
                secondaryMuscles: recoveringMuscles,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
