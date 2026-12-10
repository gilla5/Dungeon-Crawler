import 'dart:ui';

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

/// The playable levels, in order. Each entry pairs a display name with the
/// function that builds that level's [WorldMap], player spawn position, tile size,
/// the enemies that stand in it when it starts, and the boss that holds its
/// exit shut, if it has one.
final dungeonLevels =
    <
      ({
        String name,
        WorldMap Function({
          required VoidCallback onExit,
          required void Function(GameItem item) onPickup,
          bool Function()? isExitLocked,
          VoidCallback? onExitLocked,
        })
        build,
        Vector2 spawnPosition,
        double mapTileSize,
        List<EnemySpawn> enemies,
        BossType? boss,
      })
    >[
      (
        name: 'The Night Vault',
        build: buildNightVaultMap,
        // Tile (25, 56): the top-left room, near the upper bookcases.
        spawnPosition: Vector2(25, 56) * dungeonTileSize,
        mapTileSize: dungeonTileSize,
        enemies: nightVaultEnemySpawns,
        boss: null,
      ),
      (
        name: 'The Molten Depths',
        build: buildMoltenDepthsMap,
        // Tile (46, 72): Cooled Landing, the safe room at the south end.
        spawnPosition: Vector2(46, 72) * dungeonTileSize,
        mapTileSize: dungeonTileSize,
        enemies: moltenDepthsEnemySpawns,
        boss: forgeWarden,
      ),
    ];
