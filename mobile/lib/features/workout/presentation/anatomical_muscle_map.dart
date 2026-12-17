import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../domain/workout_models.dart';
import 'exercise_catalog_sheet.dart';

/// V2 realistic 3D sculpted front & back anatomical muscle map.
///
/// Renders studio-lit 3D alabaster anatomy figures (`assets/anatomy/male_front.jpg`
/// and `assets/anatomy/male_back.jpg`) with separated, anatomically grouped muscle
/// highlight overlays blended via [BlendMode.multiply] so every 3D muscle contour
/// and shadow remains clearly visible.
class AnatomicalMuscleMap extends StatelessWidget {
  const AnatomicalMuscleMap({
    super.key,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    this.height = 235,
    this.showLegend = true,
  });

  final List<MuscleGroup> primaryMuscles;
  final List<MuscleGroup> secondaryMuscles;
  final double height;
  final bool showLegend;

  List<String> _subgroupsFor(Set<MuscleGroup> active, bool isTr) {
    final labels = <String>[];
    final hasFull = active.contains(MuscleGroup.fullBody);
    if (hasFull || active.contains(MuscleGroup.chest)) {
      labels.add(isTr ? 'Üst & Alt Göğüs' : 'Upper & Lower Pecs');
    }
    if (hasFull || active.contains(MuscleGroup.shoulders)) {
      labels.add(isTr ? 'Ön/Yan/Arka Deltoid' : 'Ant/Lat/Rear Delts');
    }
    if (hasFull || active.contains(MuscleGroup.back)) {
      labels.add(isTr ? 'Trapez, Kanat & Alt Sırt' : 'Traps, Lats & Lower Back');
    }
    if (hasFull || active.contains(MuscleGroup.biceps)) {
      labels.add(isTr ? 'Biceps Uzun & Kısa Baş' : 'Biceps Long & Short Head');
    }
    if (hasFull || active.contains(MuscleGroup.triceps)) {
      labels.add(isTr ? 'Triceps Uzun & Yan Baş' : 'Triceps Long & Lateral Head');
    }
    if (hasFull || active.contains(MuscleGroup.core)) {
      labels.add(isTr ? '6-Pack & Dış Oblikler' : 'Rectus Abdominis & Obliques');
    }
    if (hasFull || active.contains(MuscleGroup.glutes)) {
      labels.add(isTr ? 'Gluteus Maximus & Medius' : 'Gluteus Max & Medius');
    }
    if (hasFull || active.contains(MuscleGroup.legs)) {
      labels.add(isTr ? 'Kuadriseps, Hamstring & Baldır' : 'Quads, Hamstrings & Calves');
    }
    return labels;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final l10n = AppLocalizations.of(context)!;
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    const primaryColor = Color(0xFFD9531E);
    const secondaryColor = Color(0xFFF2A541);

    final primarySet = primaryMuscles.toSet();
    final secondarySet = secondaryMuscles.toSet();
    final subgroups = _subgroupsFor({...primarySet, ...secondarySet}, isTr);

    return Container(
      key: const ValueKey('anatomical_muscle_map_widget'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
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
                    _Anatomy3DView(
                      assetPath: 'assets/anatomy/male_front.jpg',
                      isFront: true,
                      height: height,
                      primaryMuscles: primarySet,
                      secondaryMuscles: secondarySet,
                      primaryColor: primaryColor,
                      secondaryColor: secondaryColor,
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: height * 0.86,
                margin: const EdgeInsets.symmetric(horizontal: 6),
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
                    _Anatomy3DView(
                      assetPath: 'assets/anatomy/male_back.jpg',
                      isFront: false,
                      height: height,
                      primaryMuscles: primarySet,
                      secondaryMuscles: secondarySet,
                      primaryColor: primaryColor,
                      secondaryColor: secondaryColor,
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
            if (subgroups.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final label in subgroups)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: tokens?.borderOutline ??
                              colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Anatomy3DView extends StatelessWidget {
  const _Anatomy3DView({
    required this.assetPath,
    required this.isFront,
    required this.height,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final String assetPath;
  final bool isFront;
  final double height;
  final Set<MuscleGroup> primaryMuscles;
  final Set<MuscleGroup> secondaryMuscles;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final width = height * (9.0 / 16.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: const Color(0xFFF4F0E8)),
            Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            CustomPaint(
              painter: _AnatomicalV2OverlayPainter(
                isFront: isFront,
                primaryMuscles: primaryMuscles,
                secondaryMuscles: secondaryMuscles,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
              ),
            ),
          ],
        ),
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

/// V2 separated & anatomically grouped muscle highlight painter calibrated
/// to the 90x160 coordinate space of `male_front.jpg` and `male_back.jpg`.
class _AnatomicalV2OverlayPainter extends CustomPainter {
  _AnatomicalV2OverlayPainter({
    required this.isFront,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final bool isFront;
  final Set<MuscleGroup> primaryMuscles;
  final Set<MuscleGroup> secondaryMuscles;
  final Color primaryColor;
  final Color secondaryColor;

  void _drawRegion(
    Canvas canvas,
    Size size,
    MuscleGroup group,
    Path Function(double Function(double) sx, double Function(double) sy) buildPath,
  ) {
    double sx(double x) => (x / 90.0) * size.width;
    double sy(double y) => (y / 160.0) * size.height;

    final path = buildPath(sx, sy);
    final isFullPrimary = primaryMuscles.contains(MuscleGroup.fullBody);
    final isFullSecondary = secondaryMuscles.contains(MuscleGroup.fullBody);
    final isPrimary = primaryMuscles.contains(group) || isFullPrimary;
    final isSecondary = !isPrimary &&
        (secondaryMuscles.contains(group) || isFullSecondary);

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.multiply;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..blendMode = BlendMode.multiply;

    if (isPrimary) {
      fillPaint.color = primaryColor.withValues(alpha: 0.84);
      strokePaint
        ..color = const Color(0xFF7C2B07).withValues(alpha: 0.72)
        ..strokeWidth = 1.0;
    } else if (isSecondary) {
      fillPaint.color = secondaryColor.withValues(alpha: 0.72);
      strokePaint
        ..color = const Color(0xFFA86416).withValues(alpha: 0.65)
        ..strokeWidth = 0.9;
    } else {
      fillPaint.color = const Color(0xFF786E60).withValues(alpha: 0.05);
      strokePaint
        ..color = const Color(0xFF5F5548).withValues(alpha: 0.28)
        ..strokeWidth = 0.65;
    }

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  Path _poly(
    List<(double, double)> pts,
    double Function(double) sx,
    double Function(double) sy,
  ) {
    final p = Path()..moveTo(sx(pts.first.$1), sy(pts.first.$2));
    for (var i = 1; i < pts.length; i++) {
      p.lineTo(sx(pts[i].$1), sy(pts[i].$2));
    }
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (isFront) {
      _paintFront(canvas, size);
    } else {
      _paintBack(canvas, size);
    }
  }

  void _paintFront(Canvas canvas, Size size) {
    // Upper Traps (front peek)
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => _poly([(39, 32), (35, 34), (28, 38), (37, 38), (40, 34)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => _poly([(51, 32), (55, 34), (62, 38), (53, 38), (50, 34)], sx, sy));

    // Anterior & Lateral Deltoids
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => Path()
      ..moveTo(sx(31), sy(37))
      ..cubicTo(sx(25), sy(38), sx(22.5), sy(42.5), sx(23.5), sy(47.5))
      ..cubicTo(sx(26), sy(48.5), sx(29.5), sy(46.5), sx(31.5), sy(42.5))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => Path()
      ..moveTo(sx(59), sy(37))
      ..cubicTo(sx(65), sy(38), sx(67.5), sy(42.5), sx(66.5), sy(47.5))
      ..cubicTo(sx(64), sy(48.5), sx(60.5), sy(46.5), sx(58.5), sy(42.5))
      ..close());

    // Chest: Upper Clavicular + Lower Sternal Pecs
    _drawRegion(canvas, size, MuscleGroup.chest, (sx, sy) => Path()
      ..moveTo(sx(32.5), sy(38.5))
      ..cubicTo(sx(37), sy(37.2), sx(42.5), sy(38.2), sx(44.3), sy(40.8))
      ..lineTo(sx(44.3), sy(45))
      ..cubicTo(sx(39.5), sy(44.6), sx(34.5), sy(44), sx(31.3), sy(42.8))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.chest, (sx, sy) => Path()
      ..moveTo(sx(31.3), sy(43.4))
      ..cubicTo(sx(34.5), sy(44.6), sx(39.5), sy(45.2), sx(44.3), sy(45.6))
      ..lineTo(sx(44.3), sy(51))
      ..cubicTo(sx(39.2), sy(52.4), sx(33), sy(51.2), sx(31.2), sy(47.2))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.chest, (sx, sy) => Path()
      ..moveTo(sx(57.5), sy(38.5))
      ..cubicTo(sx(53), sy(37.2), sx(47.5), sy(38.2), sx(45.7), sy(40.8))
      ..lineTo(sx(45.7), sy(45))
      ..cubicTo(sx(50.5), sy(44.6), sx(55.5), sy(44), sx(58.7), sy(42.8))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.chest, (sx, sy) => Path()
      ..moveTo(sx(58.7), sy(43.4))
      ..cubicTo(sx(55.5), sy(44.6), sx(50.5), sy(45.2), sx(45.7), sy(45.6))
      ..lineTo(sx(45.7), sy(51))
      ..cubicTo(sx(50.8), sy(52.4), sx(57), sy(51.2), sx(58.8), sy(47.2))
      ..close());

    // Biceps: Long & Short Heads
    _drawRegion(canvas, size, MuscleGroup.biceps, (sx, sy) => Path()
      ..moveTo(sx(23.5), sy(48))
      ..cubicTo(sx(21), sy(53), sx(19.5), sy(58.5), sx(20.5), sy(62))
      ..cubicTo(sx(22.5), sy(62.5), sx(24.5), sy(59), sx(26), sy(54))
      ..lineTo(sx(26), sy(48.5))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.biceps, (sx, sy) => Path()
      ..moveTo(sx(26.6), sy(48.5))
      ..lineTo(sx(26.5), sy(54.2))
      ..cubicTo(sx(25.2), sy(58.8), sx(23.4), sy(61.8), sx(25), sy(61.5))
      ..cubicTo(sx(27.2), sy(59.5), sx(29), sy(54.5), sx(29.5), sy(50))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.biceps, (sx, sy) => Path()
      ..moveTo(sx(66.5), sy(48))
      ..cubicTo(sx(69), sy(53), sx(70.5), sy(58.5), sx(69.5), sy(62))
      ..cubicTo(sx(67.5), sy(62.5), sx(65.5), sy(59), sx(64), sy(54))
      ..lineTo(sx(64), sy(48.5))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.biceps, (sx, sy) => Path()
      ..moveTo(sx(63.4), sy(48.5))
      ..lineTo(sx(63.5), sy(54.2))
      ..cubicTo(sx(64.8), sy(58.8), sx(66.6), sy(61.8), sx(65), sy(61.5))
      ..cubicTo(sx(62.8), sy(59.5), sx(61), sy(54.5), sx(60.5), sy(50))
      ..close());

    // Core: Obliques + Separated 6-Pack Rectus Abdominis
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(32, 52.5), (33, 66), (34.8, 71.5), (38, 70.5), (37, 59), (37.5, 53)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(58, 52.5), (57, 66), (55.2, 71.5), (52, 70.5), (53, 59), (52.5, 53)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(38.5, 52.8), (44.3, 52.8), (44.3, 58), (38.8, 58)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(45.7, 52.8), (51.5, 52.8), (51.2, 58), (45.7, 58)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(38.8, 59), (44.3, 59), (44.3, 64.5), (39.2, 64.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(45.7, 59), (51.2, 59), (50.8, 64.5), (45.7, 64.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(39.3, 65.5), (44.3, 65.5), (44.3, 72.5), (40.5, 71.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.core, (sx, sy) => _poly([(45.7, 65.5), (50.7, 65.5), (49.5, 71.5), (45.7, 72.5)], sx, sy));

    // Legs Front: 3-Head Quads + Tibialis
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(32.5, 78.5), (29.8, 92), (32.5, 107), (35.2, 105.5), (34.2, 87), (35.5, 80)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(36, 80.5), (34.8, 94), (36.2, 107), (39.8, 106), (40.5, 92), (39.8, 82.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(40.5, 84), (43.5, 87), (43.2, 100), (40.2, 108.5), (39.2, 102)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(57.5, 78.5), (60.2, 92), (57.5, 107), (54.8, 105.5), (55.8, 87), (54.5, 80)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(54, 80.5), (55.2, 94), (53.8, 107), (50.2, 106), (49.5, 92), (50.2, 82.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(49.5, 84), (46.5, 87), (46.8, 100), (49.8, 108.5), (50.8, 102)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(31.5, 115.5), (30.2, 128), (34.2, 141.5), (38, 134), (39.5, 124.5), (35, 115)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(58.5, 115.5), (59.8, 128), (55.8, 141.5), (52, 134), (50.5, 124.5), (55, 115)], sx, sy));
  }

  void _paintBack(Canvas canvas, Size size) {
    // Posterior Deltoids
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => Path()
      ..moveTo(sx(32.5), sy(35.5))
      ..cubicTo(sx(25.5), sy(36.5), sx(22.5), sy(41), sx(23.5), sy(46.5))
      ..cubicTo(sx(27), sy(47.5), sx(31), sy(45), sx(33.5), sy(41))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.shoulders, (sx, sy) => Path()
      ..moveTo(sx(57.5), sy(35.5))
      ..cubicTo(sx(64.5), sy(36.5), sx(67.5), sy(41), sx(66.5), sy(46.5))
      ..cubicTo(sx(63), sy(47.5), sx(59), sy(45), sx(56.5), sy(41))
      ..close());

    // Back: Separated Traps, Teres/Infraspinatus, Lats, Erector Spinae
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(44.4, 28.5), (36.5, 34.5), (34, 38.5), (40.5, 47), (44.4, 54)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(45.6, 28.5), (53.5, 34.5), (56, 38.5), (49.5, 47), (45.6, 54)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(34, 39.5), (39.8, 47), (33.5, 48.5), (31.8, 44)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(56, 39.5), (50.2, 47), (56.5, 48.5), (58.2, 44)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(32, 49.2), (40.5, 48), (43.5, 55.5), (39.5, 63.5), (34.2, 61.5), (31.8, 55)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(58, 49.2), (49.5, 48), (46.5, 55.5), (50.5, 63.5), (55.8, 61.5), (58.2, 55)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(44.3, 56.5), (40.2, 64), (36.5, 69.5), (44.3, 69.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.back, (sx, sy) => _poly([(45.7, 56.5), (49.8, 64), (53.5, 69.5), (45.7, 69.5)], sx, sy));

    // Triceps: Separated Lateral & Long Heads (Horseshoe)
    _drawRegion(canvas, size, MuscleGroup.triceps, (sx, sy) => Path()
      ..moveTo(sx(23.5), sy(46.5))
      ..cubicTo(sx(20.5), sy(51.5), sx(18.8), sy(57.5), sx(20.2), sy(62))
      ..cubicTo(sx(22.2), sy(62.2), sx(24), sy(58.5), sx(25.2), sy(53.5))
      ..lineTo(sx(25.5), sy(47))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.triceps, (sx, sy) => Path()
      ..moveTo(sx(26.2), sy(47.2))
      ..lineTo(sx(25.8), sy(54))
      ..cubicTo(sx(24.8), sy(58.5), sx(23.2), sy(61.5), sx(24.8), sy(61.2))
      ..cubicTo(sx(27), sy(59), sx(29), sy(54), sx(29.5), sy(49))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.triceps, (sx, sy) => Path()
      ..moveTo(sx(66.5), sy(46.5))
      ..cubicTo(sx(69.5), sy(51.5), sx(71.2), sy(57.5), sx(69.8), sy(62))
      ..cubicTo(sx(67.8), sy(62.2), sx(66), sy(58.5), sx(64.8), sy(53.5))
      ..lineTo(sx(64.5), sy(47))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.triceps, (sx, sy) => Path()
      ..moveTo(sx(63.8), sy(47.2))
      ..lineTo(sx(64.2), sy(54))
      ..cubicTo(sx(65.2), sy(58.5), sx(66.8), sy(61.5), sx(65.2), sy(61.2))
      ..cubicTo(sx(63), sy(59), sx(61), sy(54), sx(60.5), sy(49))
      ..close());

    // Glutes: Separated Gluteus Medius + Maximus
    _drawRegion(canvas, size, MuscleGroup.glutes, (sx, sy) => _poly([(33, 70.5), (31, 75), (32, 79.5), (35, 74.5), (42, 70.8)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.glutes, (sx, sy) => Path()
      ..moveTo(sx(35.5), sy(75))
      ..lineTo(sx(32.2), sy(80.2))
      ..cubicTo(sx(32.5), sy(85), sx(35.5), sy(87.8), sx(40), sy(87.8))
      ..cubicTo(sx(43), sy(87.5), sx(44.3), sy(85), sx(44.4), sy(81))
      ..lineTo(sx(44.4), sy(72))
      ..cubicTo(sx(40), sy(71.5), sx(37), sy(72.8), sx(35.5), sy(75))
      ..close());
    _drawRegion(canvas, size, MuscleGroup.glutes, (sx, sy) => _poly([(57, 70.5), (59, 75), (58, 79.5), (55, 74.5), (48, 70.8)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.glutes, (sx, sy) => Path()
      ..moveTo(sx(54.5), sy(75))
      ..lineTo(sx(57.8), sy(80.2))
      ..cubicTo(sx(57.5), sy(85), sx(54.5), sy(87.8), sx(50), sy(87.8))
      ..cubicTo(sx(47), sy(87.5), sx(45.7), sy(85), sx(45.6), sy(81))
      ..lineTo(sx(45.6), sy(72))
      ..cubicTo(sx(50), sy(71.5), sx(53), sy(72.8), sx(54.5), sy(75))
      ..close());

    // Legs Back: Separated Lateral & Medial Hamstrings + 2-Head Calves
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(31.5, 88.5), (30.5, 100), (34.2, 112), (37.2, 110.5), (36.5, 98), (37, 89.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(37.8, 89.5), (37.5, 101), (38.2, 111.5), (42.5, 106), (43.8, 96), (43.8, 89.2)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(58.5, 88.5), (59.5, 100), (55.8, 112), (52.8, 110.5), (53.5, 98), (53, 89.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(52.2, 89.5), (52.5, 101), (51.8, 111.5), (47.5, 106), (46.2, 96), (46.2, 89.2)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(31.5, 115.5), (30.2, 126), (33.5, 137), (35.2, 135), (34.8, 122), (35.2, 115.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(35.8, 115.5), (35.4, 126), (36, 136.5), (39.5, 129), (40, 121.5), (38, 115.8)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(58.5, 115.5), (59.8, 126), (56.5, 137), (54.8, 135), (55.2, 122), (54.8, 115.5)], sx, sy));
    _drawRegion(canvas, size, MuscleGroup.legs, (sx, sy) => _poly([(54.2, 115.5), (54.6, 126), (54, 136.5), (50.5, 129), (50, 121.5), (52, 115.8)], sx, sy));
  }

  @override
  bool shouldRepaint(covariant _AnatomicalV2OverlayPainter oldDelegate) {
    return oldDelegate.isFront != isFront ||
        oldDelegate.primaryMuscles != primaryMuscles ||
        oldDelegate.secondaryMuscles != secondaryMuscles ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
