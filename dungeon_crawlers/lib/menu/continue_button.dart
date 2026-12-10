import 'package:flutter/material.dart';

import '../ui/game_colors.dart';

/// The start screen's way back into a saved run: CONTINUE, with [summary]
/// under it saying which run that is.
class ContinueButton extends StatelessWidget {
  const ContinueButton({
    required this.summary,
    required this.onPressed,
    super.key,
  });

  /// As wide as the start screen's other buttons, and a little taller for
  /// its second line.
  static const double width = 270;
  static const double height = 64;

  /// The hero, the dungeon and the level, on one line.
  final String summary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: GameColors.ember,
          foregroundColor: Colors.white,
          side: const BorderSide(color: GameColors.gold, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.restore_rounded, color: GameColors.gold),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'CONTINUE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // A long hero in a long dungeon is made smaller, not cut.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      summary,
                      maxLines: 1,
                      style: const TextStyle(
                        color: GameColors.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
