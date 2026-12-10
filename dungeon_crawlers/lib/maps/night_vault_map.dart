import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';

import '../inventory/inventory.dart';
import '../objects/item_pickup.dart';
import '../objects/level_exit.dart';
import '../objects/spike_trap.dart';
import '../objects/toxic_trap.dart';

/// The first level: The Night Vault.
///
/// A large dungeon map loaded directly from the SpriteFusion JSON asset
/// (`assets/images/night_vault/map.json`). [onExit] is called when the player
/// walks onto the level exit, [onPickup] when they walk onto an item.
/// [isExitLocked] and [onExitLocked] are for a level whose exit is held
/// shut, as [LevelExit] describes. Nothing holds this one, so the game
/// leaves them out.
///
/// In the map, `Props` is the solid furniture. Torches and banners are in
/// `WallDecor`, which has no collider: they hang on the wall face, which the
/// player can walk onto, so they must not block either.
WorldMap buildNightVaultMap({
  required VoidCallback onExit,
  required void Function(GameItem item) onPickup,
  bool Function()? isExitLocked,
  VoidCallback? onExitLocked,
}) {
  return WorldMapBySpritefusion(
    WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
    objectsBuilder: nightVaultObjectsBuilder(
      onExit: onExit,
      onPickup: onPickup,
      isExitLocked: isExitLocked,
      onExitLocked: onExitLocked,
    ),
  );
}

const nightVaultMapAsset = 'night_vault/map.json';

/// Keys must match layer names in the map JSON exactly: Bonfire looks the
/// builder up by layer name only, and a matched layer is not drawn as tiles.
Map<String, GameComponent Function(Vector2 position)> nightVaultObjectsBuilder({
  required VoidCallback onExit,
  required void Function(GameItem item) onPickup,
  bool Function()? isExitLocked,
  VoidCallback? onExitLocked,
}) {
  return {
    'SpikeTraps': (position) => SpikeTrap(position: position),
    'ToxicTraps': (position) => ToxicTrap(position: position),
    'Exit': (position) => LevelExit(
          position: position,
          onExit: onExit,
          isLocked: isExitLocked,
          onLocked: onExitLocked,
        ),
    'Potions': (position) => ItemPickup(
          position: position,
          item: healthPotion,
          onPickup: onPickup,
        ),
  };
}
