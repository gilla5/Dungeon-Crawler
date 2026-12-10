import 'package:flutter/material.dart';

import '../inventory/inventory.dart';
import '../player/playable_character.dart';
import '../progression/hero_progress.dart';
import '../ui/game_colors.dart';
import 'attack_label.dart';
import 'life_text.dart';
import 'xp_bar.dart';

/// The hero's panel at the top left of the HUD: the heart, the name, the
/// health and XP bars, and beside them the life count, level and attack.
class HealthPanel extends StatelessWidget {
  const HealthPanel({
    required this.character,
    required this.life,
    required this.maxLife,
    required this.progress,
    required this.inventory,
    super.key,
  });

  final PlayableCharacter character;
  final double life;
  final double maxLife;
  final HeroProgress progress;
  final Inventory inventory;

  /// At this much life or less, the heart and the bar turn a brighter red.
  static const double lowLife = 30;

  /// How wide the health bar is, and the XP bar under it.
  static const double barWidth = 120;

  static const _healthyRed = Color(0xFFE53935);

  @override
  Widget build(BuildContext context) {
    final healthy = life > lowLife;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: GameColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.favorite_rounded,
            color: healthy ? _healthyRed : Colors.redAccent,
            size: 20,
          ),
          const SizedBox(width: 8),
          // Flexible: on a screen too narrow for it all, the name and the
          // two bars give way, and the life count beside them does not.
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  character.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: character.accentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: barWidth,
                  height: 8,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (life / maxLife).clamp(0.0, 1.0),
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        healthy ? _healthyRed : Colors.red,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                XpBar(progress: progress, width: barWidth),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                lifeText(life, maxLife),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              LevelLabel(progress: progress),
              const SizedBox(height: 1),
              AttackLabel(
                attackStat: character.attackStat,
                inventory: inventory,
                progress: progress,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
