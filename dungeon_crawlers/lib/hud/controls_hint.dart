import 'package:flutter/material.dart';

import '../ui/game_colors.dart';

/// The hint for a player using the on-screen joystick and action buttons.
const touchControlsHint =
    'Joystick to move • Sword to attack • Shield to block • ⚙ for Settings';

/// The hint for a player on a keyboard, with the on-screen controls hidden.
const keyboardControlsHint =
    'WASD/Arrows to move • Space to Attack • Shift/F to block • '
    'Esc to pause • ⚙ for Settings';

/// The line of help at the bottom of the game screen. It names the controls
/// the player can see: a phone has no Space key to attack with.
String controlsHint({required bool touchControls}) {
  return touchControls ? touchControlsHint : keyboardControlsHint;
}

/// The pill at the bottom of the game screen that holds [controlsHint].
class ControlsHintPill extends StatelessWidget {
  const ControlsHintPill({required this.touchControls, super.key});

  final bool touchControls;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.gold.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            color: GameColors.gold,
            size: 16,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              controlsHint(touchControls: touchControls),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
