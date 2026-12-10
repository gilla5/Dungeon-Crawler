import 'package:flutter/material.dart';

import '../inventory/inventory.dart';
import '../player/hero_combat.dart';
import '../progression/hero_progress.dart';

/// The damage of the hero's blow, as 'ATK 25', for the health panel under
/// the level. Worked out by [HeroCombat.attackDamage] from the same three
/// things the hero's own blow is: the character's attack stat, the
/// equipped weapon and the level.
///
/// It listens to the inventory and the progress itself, as [LevelLabel]
/// does, so equipping a weapon or gaining a level redraws this and nothing
/// else.
class AttackLabel extends StatelessWidget {
  const AttackLabel({
    required this.attackStat,
    required this.inventory,
    required this.progress,
    super.key,
  });

  final int attackStat;
  final Inventory inventory;
  final HeroProgress progress;

  /// What the label says for the hero as it is now.
  String get text {
    final damage = HeroCombat.attackDamage(
      attackStat: attackStat,
      weaponBonus: inventory.damageBonus,
      levelBonus: progress.damageBonus,
    );
    return 'ATK ${damage.toInt()}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([inventory, progress]),
      builder: (context, _) => Text(
        text,
        style: const TextStyle(
          color: Color(0xFFFFB43C),
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          // As tight as the level above it. Together the two lines make the
          // health panel only a few pixels taller: on a phone on its side
          // the joystick's touch area starts not far below it.
          height: 1,
        ),
      ),
    );
  }
}
