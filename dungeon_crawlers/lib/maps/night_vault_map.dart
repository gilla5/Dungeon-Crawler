import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';

import '../objects/level_exit.dart';
import '../objects/spike_trap.dart';
import '../objects/toxic_trap.dart';

/// Level 2 - The Night Vault.
///
/// A large dungeon map loaded directly from the SpriteFusion JSON asset
/// (`assets/images/night_vault/map.json`). [onExit] is called when the player
/// walks onto the level exit.
WorldMap buildNightVaultMap({required VoidCallback onExit}) {
  return WorldMapBySpritefusion(
    WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
    objectsBuilder: nightVaultObjectsBuilder(onExit: onExit),
  );
}

const nightVaultMapAsset = 'night_vault/map.json';

/// Keys must match layer names in the map JSON exactly: Bonfire looks the
/// builder up by layer name only, and a matched layer is not drawn as tiles.
Map<String, GameComponent Function(Vector2 position)> nightVaultObjectsBuilder({
  required VoidCallback onExit,
}) {
  return {
    'SpikeTraps': (position) => SpikeTrap(position: position),
    'ToxicTraps': (position) => ToxicTrap(position: position),
    'Exit': (position) => LevelExit(position: position, onExit: onExit),
  };
}
