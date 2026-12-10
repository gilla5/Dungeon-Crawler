import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';

import '../enemies/boss_type.dart';
import '../enemies/enemy_spawns.dart';
import '../inventory/inventory.dart';
import '../maps/dungeon_tile.dart';
import '../maps/molten_depths_map.dart';
import '../maps/night_vault_map.dart';
import '../save/run_checkpoint.dart';

/// What CONTINUE and the warning before a new run say of a saved run: who,
/// where, and how far along.
String runSummary(RunCheckpoint run) {
  return '${run.character.name} \u00b7 ${dungeonLevels[run.levelIndex].name} '
      '\u00b7 LV ${run.progress.level}';
}

/// Builds a level's [WorldMap], wired to what the game page does when the
/// hero leaves it, picks something up, or meets its locked exit.
typedef DungeonMapBuilder =
    WorldMap Function({
      required VoidCallback onExit,
      required void Function(GameItem item) onPickup,
      bool Function()? isExitLocked,
      VoidCallback? onExitLocked,
    });

/// One playable level: how the dungeon choice shows it, and what the game
/// needs to build it.
class DungeonLevel {
  const DungeonLevel({
    required this.name,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.build,
    required this.spawnPosition,
    required this.mapTileSize,
    required this.enemies,
    this.boss,
  });

  final String name;

  /// The line under [name] on the dungeon choice.
  final String subtitle;

  /// The colour of the round badge on the dungeon choice, behind [icon].
  final Color color;
  final IconData icon;

  final DungeonMapBuilder build;

  /// Where the hero stands when the level starts.
  final Vector2 spawnPosition;
  final double mapTileSize;

  /// The enemies that stand in the level when it starts.
  final List<EnemySpawn> enemies;

  /// The boss that holds the exit shut, if the level has one.
  final BossType? boss;
}

/// The playable levels, in order.
final dungeonLevels = <DungeonLevel>[
  DungeonLevel(
    name: 'The Night Vault',
    subtitle: 'A silent vault of forgotten secrets',
    color: const Color(0xFF167D7A),
    icon: Icons.nightlight_round,
    build: buildNightVaultMap,
    // Tile (25, 56): the top-left room, near the upper bookcases.
    spawnPosition: Vector2(25, 56) * dungeonTileSize,
    mapTileSize: dungeonTileSize,
    enemies: nightVaultEnemySpawns,
  ),
  DungeonLevel(
    name: 'The Molten Depths',
    subtitle: 'Lava, ash, and a dangerous descent',
    color: const Color(0xFF9B401F),
    icon: Icons.local_fire_department_rounded,
    build: buildMoltenDepthsMap,
    // Tile (46, 72): Cooled Landing, the safe room at the south end.
    spawnPosition: Vector2(46, 72) * dungeonTileSize,
    mapTileSize: dungeonTileSize,
    enemies: moltenDepthsEnemySpawns,
    boss: forgeWarden,
  ),
];
