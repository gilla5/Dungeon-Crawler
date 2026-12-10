import 'package:flutter/material.dart';

import '../hud/life_text.dart';
import '../progression/hero_progress.dart';
import '../ui/game_colors.dart';
import 'inventory.dart';

/// Inventory and equipment dialog: one weapon slot and the carried items,
/// and the hero's level over them when [progress] is given.
///
/// Life and damage are read through callbacks each time the panel rebuilds,
/// so the numbers follow the live player after a potion or an equip.
class InventoryPanel extends StatelessWidget {
  const InventoryPanel({
    required this.inventory,
    required this.currentLife,
    required this.maxLife,
    required this.attackDamage,
    required this.onUsePotion,
    this.progress,
    super.key,
  });

  final Inventory inventory;
  final double Function() currentLife;
  final double Function() maxLife;
  final double? Function() attackDamage;
  final VoidCallback onUsePotion;

  /// The hero's level and experience, read each time the panel rebuilds as
  /// the callbacks are. Null for a panel that is not to show them.
  final HeroProgress? progress;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: GameColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: GameColors.gold, width: 2),
      ),
      title: const Text(
        'INVENTORY',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: GameColors.gold,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 4,
        ),
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: Listenable.merge([inventory, progress]),
            builder: (context, _) => _buildContent(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CLOSE', style: TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }

  Widget _buildContent() {
    final life = currentLife();
    final max = maxLife();
    final damage = attackDamage();
    final equipped = inventory.equippedWeapon;
    final progress = this.progress;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (progress != null) ...[
          _heading('HERO'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Level ${progress.level}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // Never as 'n/m' alone: that is how life is written.
          Text(
            progress.isMaxLevel
                ? 'XP: MAX'
                : 'XP: ${progress.xp} of ${progress.xpForNextLevel} '
                      'to level ${progress.level + 1}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 16),
        ],
        _heading('WEAPON'),
        if (equipped == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('Empty slot', style: TextStyle(color: Colors.white38)),
          )
        else
          _itemRow(
            item: equipped,
            title: equipped.name,
            buttonLabel: 'UNEQUIP',
            onPressed: inventory.unequip,
          ),
        Text(
          'Attack damage: ${damage == null ? '-' : damage.toInt()}',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 16),
        _heading('ITEMS'),
        _itemRow(
          item: healthPotion,
          title: '${healthPotion.name} ×${inventory.potions}',
          buttonLabel: 'USE',
          onPressed: inventory.canUsePotion(currentLife: life, maxLife: max)
              ? onUsePotion
              : null,
        ),
        for (final weapon in inventory.carriedWeapons)
          _itemRow(
            item: weapon,
            title: weapon.name,
            buttonLabel: 'EQUIP',
            onPressed: () => inventory.equip(weapon),
          ),
        const SizedBox(height: 8),
        Text(
          'Health: ${lifeText(life, max)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _heading(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: GameColors.gold,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        letterSpacing: 2,
      ),
    );
  }

  Widget _itemRow({
    required GameItem item,
    required String title,
    required String buttonLabel,
    required VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(
            item.icon,
            color: item.kind == ItemKind.potion
                ? const Color(0xFFE53935)
                : const Color(0xFFFFB43C),
            size: 26,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  item.description,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.ember,
              foregroundColor: Colors.white,
            ),
            onPressed: onPressed,
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
