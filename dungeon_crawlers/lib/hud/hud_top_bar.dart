import 'package:flutter/material.dart';

import '../ui/game_colors.dart';

/// The row of buttons along the top of the HUD, and the level's name after
/// them: pause, quit, settings, and the inventory with the potions carried.
class HudTopBar extends StatelessWidget {
  const HudTopBar({
    required this.levelName,
    required this.potions,
    required this.onPause,
    required this.onQuit,
    required this.onSettings,
    required this.onInventory,
    super.key,
  });

  final String levelName;
  final int potions;
  final VoidCallback onPause;
  final VoidCallback onQuit;
  final VoidCallback onSettings;
  final VoidCallback onInventory;

  /// The most the level's name may take, on a screen with room to spare.
  static const double _maxNameWidth = 160;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Flexible, and the level's name in it: with four buttons a screen
        // 360 wide has 140 left for the name, which gives way before the
        // row overflows.
        Flexible(
          child: Row(
            children: [
              IconButton(
                onPressed: onPause,
                tooltip: 'Pause',
                color: GameColors.gold,
                icon: const Icon(Icons.pause_rounded),
              ),
              IconButton(
                onPressed: onQuit,
                tooltip: 'Quit to main menu',
                color: Colors.white,
                icon: const Icon(Icons.exit_to_app_rounded),
              ),
              IconButton(
                onPressed: onSettings,
                tooltip: 'Game Settings',
                color: GameColors.gold,
                icon: const Icon(Icons.settings_rounded),
              ),
              IconButton(
                onPressed: onInventory,
                tooltip: 'Inventory',
                color: GameColors.gold,
                icon: Badge(
                  isLabelVisible: potions > 0,
                  label: Text('$potions'),
                  child: const Icon(Icons.backpack_rounded),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxNameWidth),
                  child: Text(
                    levelName,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
