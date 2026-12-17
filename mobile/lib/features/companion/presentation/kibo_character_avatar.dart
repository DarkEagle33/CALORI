import 'package:flutter/material.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../domain/companion_models.dart';

/// Builder signature for plugging a future Rive animation widget into [KiboCharacterSlot].
typedef KiboRiveRendererBuilder = Widget Function(
  BuildContext context,
  KiboAnimationState animationState,
  KiboFacialExpression expression,
);

/// Rive-ready character slot for Kibo.
///
/// Renders the approved 3D mascot portrait assets (`assets/kibo/kibo_*.jpg`)
/// with smooth [AnimatedSwitcher] state transitions and graceful vector fallback,
/// while preserving [riveBuilder] so future Rive `.riv` state machines can drop in
/// without modifying screens.
class KiboCharacterSlot extends StatelessWidget {
  const KiboCharacterSlot({
    super.key,
    required this.animationState,
    required this.expression,
    this.size = 58,
    this.isHydrationMode = false,
    this.ringAccentColor,
    this.riveBuilder,
  });

  final KiboAnimationState animationState;
  final KiboFacialExpression expression;
  final double size;
  final bool isHydrationMode;
  final Color? ringAccentColor;
  final KiboRiveRendererBuilder? riveBuilder;

  /// Resolves the canonical 3D mascot asset path for a given mood/state.
  static String assetPathForState(
    KiboAnimationState animationState, {
    bool isHydrationMode = false,
  }) {
    if (isHydrationMode && animationState != KiboAnimationState.happy) {
      return 'assets/kibo/kibo_hydration.jpg';
    }
    switch (animationState) {
      case KiboAnimationState.happy:
        return 'assets/kibo/kibo_happy.jpg';
      case KiboAnimationState.thinking:
        return 'assets/kibo/kibo_thinking.jpg';
      case KiboAnimationState.workout:
        return 'assets/kibo/kibo_workout.jpg';
      case KiboAnimationState.resting:
        return 'assets/kibo/kibo_resting.jpg';
      case KiboAnimationState.idle:
      case KiboAnimationState.encouraging:
        return 'assets/kibo/kibo_encouraging.jpg';
    }
  }

  /// Resolves a cohesive accent ring color for each Kibo mood state.
  static Color accentColorForState(
    KiboAnimationState animationState, {
    bool isHydrationMode = false,
  }) {
    if (isHydrationMode && animationState != KiboAnimationState.happy) {
      return const Color(0xFF0EA5E9);
    }
    switch (animationState) {
      case KiboAnimationState.happy:
        return const Color(0xFFF59E0B);
      case KiboAnimationState.thinking:
        return const Color(0xFF8B5CF6);
      case KiboAnimationState.workout:
        return const Color(0xFF10B981);
      case KiboAnimationState.resting:
        return const Color(0xFF6366F1);
      case KiboAnimationState.idle:
      case KiboAnimationState.encouraging:
        return KiboCharacterColors.outfitForestGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (riveBuilder != null) {
      return SizedBox(
        width: size,
        height: size,
        child: riveBuilder!(context, animationState, expression),
      );
    }

    final assetPath = assetPathForState(
      animationState,
      isHydrationMode: isHydrationMode,
    );
    final accent = ringAccentColor ??
        accentColorForState(
          animationState,
          isHydrationMode: isHydrationMode,
        );

    return Semantics(
      label: 'Kibo Red Panda Companion (${animationState.stateMachineKey})',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: KiboCharacterColors.furCream,
          border: Border.all(
            color: accent.withValues(alpha: 0.55),
            width: size >= 52 ? 2.2 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.16),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipOval(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Image.asset(
              assetPath,
              key: ValueKey<String>(assetPath),
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => CustomPaint(
                size: Size.square(size),
                painter: _KiboRedPandaPlaceholderPainter(
                  animationState: animationState,
                  expression: expression,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KiboRedPandaPlaceholderPainter extends CustomPainter {
  const _KiboRedPandaPlaceholderPainter({
    required this.animationState,
    required this.expression,
  });

  final KiboAnimationState animationState;
  final KiboFacialExpression expression;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Soft circular backdrop halo (using fixed warm cream tint)
    final haloPaint = Paint()
      ..color = KiboCharacterColors.furCream
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.5, h * 0.52), w * 0.46, haloPaint);

    // 2. Ears (Dark brown outer + cream inner tufts)
    final earDarkPaint = Paint()..color = KiboCharacterColors.earDarkBrown;
    final creamPaint = Paint()..color = KiboCharacterColors.furCream;

    canvas.drawCircle(Offset(w * 0.24, h * 0.24), w * 0.14, earDarkPaint);
    canvas.drawCircle(Offset(w * 0.76, h * 0.24), w * 0.14, earDarkPaint);
    canvas.drawCircle(Offset(w * 0.24, h * 0.25), w * 0.08, creamPaint);
    canvas.drawCircle(Offset(w * 0.76, h * 0.25), w * 0.08, creamPaint);

    // 3. Forest-green sports outfit / jersey torso (Fixed #1E5631)
    final outfitPaint = Paint()..color = KiboCharacterColors.outfitForestGreen;
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.22, h * 0.62, w * 0.56, h * 0.30),
      Radius.circular(w * 0.16),
    );
    canvas.drawRRect(torsoRect, outfitPaint);

    // Gold trim collar on sports jersey
    final goldPaint = Paint()..color = KiboCharacterColors.pawGold;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.38, h * 0.63, w * 0.24, h * 0.05),
        Radius.circular(w * 0.03),
      ),
      goldPaint,
    );

    // 4. Rounded 3D-proportioned Red Panda head (Fixed orange/red #E06324)
    final furPaint = Paint()..color = KiboCharacterColors.furOrange;
    final headRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.18, h * 0.20, w * 0.64, h * 0.48),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(headRect, furPaint);

    // Cream cheek patches & snout
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.33, h * 0.50),
        width: w * 0.18,
        height: h * 0.14,
      ),
      creamPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.67, h * 0.50),
        width: w * 0.18,
        height: h * 0.14,
      ),
      creamPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.53),
        width: w * 0.26,
        height: h * 0.17,
      ),
      creamPaint,
    );

    // 5. Green sports headband (#174928) with Golden Paw emblem (#F2B705)
    final headbandPaint = Paint()..color = KiboCharacterColors.headbandGreen;
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.19, h * 0.27, w * 0.62, h * 0.11),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(bandRect, headbandPaint);

    // Golden paw logo at center of headband
    canvas.drawCircle(Offset(w * 0.50, h * 0.335), w * 0.038, goldPaint);
    canvas.drawCircle(Offset(w * 0.455, h * 0.305), w * 0.016, goldPaint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.295), w * 0.016, goldPaint);
    canvas.drawCircle(Offset(w * 0.545, h * 0.305), w * 0.016, goldPaint);

    // 6. Eyes & nose
    canvas.drawCircle(Offset(w * 0.38, h * 0.46), w * 0.035, earDarkPaint);
    canvas.drawCircle(Offset(w * 0.62, h * 0.46), w * 0.035, earDarkPaint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.51), w * 0.03, earDarkPaint);
  }

  @override
  bool shouldRepaint(covariant _KiboRedPandaPlaceholderPainter oldDelegate) {
    return oldDelegate.animationState != animationState ||
        oldDelegate.expression != expression;
  }
}
