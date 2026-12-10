import 'package:flutter/material.dart';

import '../progression/hero_progress.dart';
import '../ui/game_colors.dart';

// The hero's level and experience on the HUD, as two small pieces that sit
// in the health panel. Each listens to the progress itself, so a kill
// redraws these and nothing else: not the page, and not the game under it.

/// The hero's level, as 'LV 3'.
class LevelLabel extends StatelessWidget {
  const LevelLabel({required this.progress, super.key});

  final HeroProgress progress;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => Text(
        'LV ${progress.level}',
        style: const TextStyle(
          color: GameColors.gold,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          // A line box no taller than the letters: the attack line under
          // this must not make the health panel taller than it can be.
          height: 1,
        ),
      ),
    );
  }
}

/// How far the hero is towards the next level: a thin gold bar, full at the
/// highest level.
///
/// It shows no numbers. The health panel counts life out as '90/100', and
/// experience written the same way beside it could be read as life; the
/// inventory panel has the numbers.
class XpBar extends StatelessWidget {
  const XpBar({required this.progress, this.width = 120, super.key});

  final HeroProgress progress;
  final double width;

  /// Thin: the panel must not grow into what is under it.
  static const double height = 3;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: ListenableBuilder(
          listenable: progress,
          builder: (context, _) => LinearProgressIndicator(
            value: progress.fraction,
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation<Color>(GameColors.gold),
            semanticsLabel: 'Experience towards the next level',
            // A share, as the boss's bar gives: Flutter takes nothing but
            // a number for the value of a progress bar.
            semanticsValue: '${(progress.fraction * 100).round()}%',
          ),
        ),
      ),
    );
  }
}
