import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/calori_theme_palette.dart';
import '../domain/exercise_media_catalog.dart';
import '../domain/workout_models.dart';

/// Real 2-frame (Start ↔ Peak) exercise demonstration photo player.
///
/// Automatically alternates between the exercise's Start Position (`0.jpg`)
/// and Peak / Execution Position (`1.jpg`) with Play/Pause and manual frame
/// controls, degrading gracefully when offline or in headless widget tests.
class ExerciseDemoPlayer extends StatefulWidget {
  const ExerciseDemoPlayer({
    super.key,
    required this.exercise,
    this.height = 200,
  });

  final Exercise exercise;
  final double height;

  @override
  State<ExerciseDemoPlayer> createState() => _ExerciseDemoPlayerState();
}

class _ExerciseDemoPlayerState extends State<ExerciseDemoPlayer> {
  Timer? _timer;
  int _frameIndex = 0;
  bool _isPlaying = true;

  @override
  void initState() {
    super.initState();
    _startLoop();
  }

  @override
  void didUpdateWidget(covariant ExerciseDemoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      _frameIndex = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLoop() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      if (!mounted || !_isPlaying) return;
      setState(() {
        _frameIndex = _frameIndex == 0 ? 1 : 0;
      });
    });
  }

  void _selectFrame(int index) {
    setState(() {
      _isPlaying = false;
      _frameIndex = index;
    });
  }

  void _togglePlay() {
    setState(() {
      _isPlaying = !_isPlaying;
    });
  }

  @override
  Widget build(BuildContext context) {
    final demo = ExerciseMediaCatalog.resolveForExercise(widget.exercise);
    if (demo == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = Localizations.localeOf(context).languageCode == 'tr';

    final currentUrl =
        _frameIndex == 0 ? demo.startPhotoUrl : demo.peakPhotoUrl;
    final phaseLabel = _frameIndex == 0
        ? (isTr ? '1 / 2 • Başlangıç Pozisyonu' : '1 / 2 • Start Position')
        : (isTr ? '2 / 2 • Uygulama / Tepe' : '2 / 2 • Execution / Peak');

    return Container(
      key: const ValueKey('exercise_demo_player_widget'),
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1B1917),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            currentUrl,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colorScheme.primary,
                ),
              );
            },
            errorBuilder: (_, _, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fitness_center_rounded,
                    size: 32,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isTr
                        ? 'Fotoğraf çevrimdışı modda yüklenemedi'
                        : 'Demo photo unavailable offline',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Top-left Phase Pill
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                phaseLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),

          // Bottom-right Frame & Play/Pause Controls
          Positioned(
            bottom: 10,
            right: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _OverlayMiniButton(
                  label: isTr ? 'Kare 1' : 'Frame 1',
                  selected: _frameIndex == 0 && !_isPlaying,
                  onTap: () => _selectFrame(0),
                ),
                const SizedBox(width: 6),
                _OverlayMiniButton(
                  label: isTr ? 'Kare 2' : 'Frame 2',
                  selected: _frameIndex == 1 && !_isPlaying,
                  onTap: () => _selectFrame(1),
                ),
                const SizedBox(width: 6),
                _OverlayMiniButton(
                  label: _isPlaying
                      ? (isTr ? 'Duraklat' : 'Pause')
                      : (isTr ? 'Oynat' : 'Play'),
                  isPrimary: true,
                  onTap: _togglePlay,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayMiniButton extends StatelessWidget {
  const _OverlayMiniButton({
    required this.label,
    required this.onTap,
    this.selected = false,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = isPrimary
        ? colorScheme.primary
        : (selected
            ? Colors.white.withValues(alpha: 0.92)
            : Colors.black.withValues(alpha: 0.65));
    final fg = isPrimary
        ? colorScheme.onPrimary
        : (selected ? Colors.black : Colors.white);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact rounded exercise preview thumbnail displayed next to exercise names
/// in catalogs and workout lists so users can recognize movements at a glance.
class ExerciseThumbnail extends StatelessWidget {
  const ExerciseThumbnail({
    super.key,
    required this.exercise,
    this.width = 52,
    this.height = 42,
  });

  final Exercise exercise;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = Theme.of(context).extension<CaloriThemeTokens>();
    final demo = ExerciseMediaCatalog.resolveForExercise(exercise);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: tokens?.borderOutline ?? colorScheme.outlineVariant,
          ),
        ),
        child: demo != null
            ? Image.network(
                demo.peakPhotoUrl,
                width: width,
                height: height,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  Icons.fitness_center_rounded,
                  size: 20,
                  color: colorScheme.primary,
                ),
              )
            : Icon(
                Icons.fitness_center_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
      ),
    );
  }
}
