import 'package:flutter/material.dart';

import '../ui/game_colors.dart';

/// A line of news under the health panel: a pickup, a kill, a level gained.
class HudMessageLine extends StatelessWidget {
  const HudMessageLine({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, left: 4),
        child: Text(
          text,
          style: const TextStyle(
            color: GameColors.gold,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            shadows: [Shadow(blurRadius: 4, color: Colors.black)],
          ),
        ),
      ),
    );
  }
}
