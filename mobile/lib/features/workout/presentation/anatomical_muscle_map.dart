import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../domain/workout_models.dart';
import 'exercise_catalog_sheet.dart';

/// Clean, minimalist front & back anatomical muscle highlight diagram rendered
/// locally via [CustomPainter] — zero network dependency and fully aligned with
/// CALORI's warm cream & terracotta palette.
class AnatomicalMuscleMap extends StatelessWidget {
  const AnatomicalMuscleMap({
    super.key,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    this.height = 190,
    this.showLegend = true,
  });

  final List<MuscleGroup> primaryMuscles;
  final List<MuscleGroup> secondaryMuscles;
  final double height;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final l10n = AppLocalizations.of(context)!;
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    final primaryColor = colorScheme.primary;
    const secondaryColor = Color(0xFFE89B4C);
    final baseColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.16);
    final outlineColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.34);

    final primarySet = primaryMuscles.toSet();
    final secondarySet = secondaryMuscles.toSet();

    return Container(
      key: const ValueKey('anatomical_muscle_map_widget'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      isTr ? 'ÖN GÖRÜNÜM' : 'FRONT VIEW',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: height,
                      width: 118,
                      child: CustomPaint(
                        painter: _AnatomicalBodyPainter(
                          isFront: true,
                          primaryMuscles: primarySet,
                          secondaryMuscles: secondarySet,
                          primaryColor: primaryColor,
                          secondaryColor: secondaryColor,
                          baseColor: baseColor,
                          outlineColor: outlineColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: height * 0.82,
                color: tokens?.borderOutline ?? colorScheme.outlineVariant,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      isTr ? 'ARKA GÖRÜNÜM' : 'BACK VIEW',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: height,
                      width: 118,
                      child: CustomPaint(
                        painter: _AnatomicalBodyPainter(
                          isFront: false,
                          primaryMuscles: primarySet,
                          secondaryMuscles: secondarySet,
                          primaryColor: primaryColor,
                          secondaryColor: secondaryColor,
                          baseColor: baseColor,
                          outlineColor: outlineColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showLegend) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                if (primaryMuscles.isNotEmpty)
                  _LegendPill(
                    color: primaryColor,
                    label:
                        '${isTr ? 'Birincil' : 'Primary'}: '
                        '${primaryMuscles.map((m) => localizedMuscleGroupName(l10n, m)).join(', ')}',
                  ),
                if (secondaryMuscles.isNotEmpty)
                  _LegendPill(
                    color: secondaryColor,
                    label:
                        '${isTr ? 'İkincil' : 'Secondary'}: '
                        '${secondaryMuscles.map((m) => localizedMuscleGroupName(l10n, m)).join(', ')}',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  const _LegendPill({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _AnatomicalBodyPainter extends CustomPainter {
  _AnatomicalBodyPainter({
    required this.isFront,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.primaryColor,
    required this.secondaryColor,
    required this.baseColor,
    required this.outlineColor,
  });

  final bool isFront;
  final Set<MuscleGroup> primaryMuscles;
  final Set<MuscleGroup> secondaryMuscles;
  final Color primaryColor;
  final Color secondaryColor;
  final Color baseColor;
  final Color outlineColor;

  Paint _paintFor(MuscleGroup group) {
    final bool isFullPrimary = primaryMuscles.contains(MuscleGroup.fullBody);
    final bool isFullSecondary = secondaryMuscles.contains(MuscleGroup.fullBody);
    Color fill;
    if (primaryMuscles.contains(group) || isFullPrimary) {
      fill = primaryColor;
    } else if (secondaryMuscles.contains(group) || isFullSecondary) {
      fill = secondaryColor;
    } else {
      fill = baseColor;
    }
    return Paint()
      ..color = fill
      ..style = PaintingStyle.fill;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    final basePaint = Paint()
      ..color = baseColor
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    void drawMuscleRRect(Rect rect, Radius radius, MuscleGroup group) {
      final rrect = RRect.fromRectAndRadius(rect, radius);
      canvas.drawRRect(rrect, _paintFor(group));
      canvas.drawRRect(rrect, strokePaint);
    }

    // 1. Head & Neck
    canvas.drawCircle(Offset(cx, h * 0.085), w * 0.11, basePaint);
    canvas.drawCircle(Offset(cx, h * 0.085), w * 0.11, strokePaint);
    final neckRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, h * 0.165), width: w * 0.11, height: h * 0.055),
      const Radius.circular(4),
    );
    canvas.drawRRect(neckRect, basePaint);

    // 2. Shoulders (Deltoids — visible both front and back)
    final shoulderRadius = Radius.circular(w * 0.08);
    drawMuscleRRect(
      Rect.fromCenter(center: Offset(cx - w * 0.25, h * 0.235), width: w * 0.15, height: h * 0.085),
      shoulderRadius,
      MuscleGroup.shoulders,
    );
    drawMuscleRRect(
      Rect.fromCenter(center: Offset(cx + w * 0.25, h * 0.235), width: w * 0.15, height: h * 0.085),
      shoulderRadius,
      MuscleGroup.shoulders,
    );

    if (isFront) {
      // FRONT: Chest (Pectorals — left & right)
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.095, h * 0.265), width: w * 0.17, height: h * 0.10),
        const Radius.circular(8),
        MuscleGroup.chest,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.095, h * 0.265), width: w * 0.17, height: h * 0.10),
        const Radius.circular(8),
        MuscleGroup.chest,
      );

      // FRONT: Core / Abs (3 stacked segments)
      for (var i = 0; i < 3; i++) {
        final y = h * (0.355 + i * 0.052);
        drawMuscleRRect(
          Rect.fromCenter(center: Offset(cx, y), width: w * 0.21, height: h * 0.044),
          const Radius.circular(5),
          MuscleGroup.core,
        );
      }

      // FRONT: Biceps (Upper Arms)
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.285, h * 0.345), width: w * 0.11, height: h * 0.135),
        const Radius.circular(7),
        MuscleGroup.biceps,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.285, h * 0.345), width: w * 0.11, height: h * 0.135),
        const Radius.circular(7),
        MuscleGroup.biceps,
      );

      // Forearms (neutral base)
      for (final sign in [-1.0, 1.0]) {
        final forearm = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + sign * w * 0.31, h * 0.48), width: w * 0.09, height: h * 0.13),
          const Radius.circular(6),
        );
        canvas.drawRRect(forearm, basePaint);
        canvas.drawRRect(forearm, strokePaint);
      }

      // Pelvis / Hip connector
      final pelvis = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.525), width: w * 0.32, height: h * 0.06),
        const Radius.circular(8),
      );
      canvas.drawRRect(pelvis, basePaint);

      // FRONT: Quadriceps (Upper Legs)
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.105, h * 0.665), width: w * 0.16, height: h * 0.215),
        const Radius.circular(10),
        MuscleGroup.legs,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.105, h * 0.665), width: w * 0.16, height: h * 0.215),
        const Radius.circular(10),
        MuscleGroup.legs,
      );

      // Shins / Lower Legs
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.105, h * 0.865), width: w * 0.115, height: h * 0.175),
        const Radius.circular(8),
        MuscleGroup.legs,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.105, h * 0.865), width: w * 0.115, height: h * 0.175),
        const Radius.circular(8),
        MuscleGroup.legs,
      );
    } else {
      // BACK: Upper Back / Traps & Lats
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx, h * 0.255), width: w * 0.34, height: h * 0.115),
        const Radius.circular(10),
        MuscleGroup.back,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx, h * 0.385), width: w * 0.26, height: h * 0.125),
        const Radius.circular(9),
        MuscleGroup.back,
      );

      // BACK: Triceps (Upper Arms)
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.285, h * 0.345), width: w * 0.11, height: h * 0.135),
        const Radius.circular(7),
        MuscleGroup.triceps,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.285, h * 0.345), width: w * 0.11, height: h * 0.135),
        const Radius.circular(7),
        MuscleGroup.triceps,
      );

      // Forearms
      for (final sign in [-1.0, 1.0]) {
        final forearm = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + sign * w * 0.31, h * 0.48), width: w * 0.09, height: h * 0.13),
          const Radius.circular(6),
        );
        canvas.drawRRect(forearm, basePaint);
        canvas.drawRRect(forearm, strokePaint);
      }

      // BACK: Glutes (Left & Right)
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.095, h * 0.525), width: w * 0.175, height: h * 0.105),
        const Radius.circular(11),
        MuscleGroup.glutes,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.095, h * 0.525), width: w * 0.175, height: h * 0.105),
        const Radius.circular(11),
        MuscleGroup.glutes,
      );

      // BACK: Hamstrings
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.105, h * 0.685), width: w * 0.155, height: h * 0.185),
        const Radius.circular(10),
        MuscleGroup.legs,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.105, h * 0.685), width: w * 0.155, height: h * 0.185),
        const Radius.circular(10),
        MuscleGroup.legs,
      );

      // BACK: Calves
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx - w * 0.105, h * 0.865), width: w * 0.12, height: h * 0.17),
        const Radius.circular(9),
        MuscleGroup.legs,
      );
      drawMuscleRRect(
        Rect.fromCenter(center: Offset(cx + w * 0.105, h * 0.865), width: w * 0.12, height: h * 0.17),
        const Radius.circular(9),
        MuscleGroup.legs,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnatomicalBodyPainter oldDelegate) {
    return oldDelegate.isFront != isFront ||
        oldDelegate.primaryMuscles != primaryMuscles ||
        oldDelegate.secondaryMuscles != secondaryMuscles ||
        oldDelegate.primaryColor != primaryColor;
  }
}
