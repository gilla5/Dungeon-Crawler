import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';

import '../objects/spike_trap.dart';
import '../objects/toxic_trap.dart';

/// Level 2 - The Night Vault.
///
/// A large dungeon map loaded directly from the SpriteFusion JSON asset
/// (`assets/images/night_vault/map.json`).
WorldMap buildNightVaultMap() {
  return WorldMapBySpritefusion(
    WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
    objectsBuilder: nightVaultObjectsBuilder,
  );
}

const nightVaultMapAsset = 'night_vault/map.json';

/// Keys must match layer names in the map JSON exactly: Bonfire looks the
/// builder up by layer name only, and a matched layer is not drawn as tiles.
final Map<String, GameComponent Function(Vector2 position)>
    nightVaultObjectsBuilder = {
  'SpikeTraps': (position) => SpikeTrap(position: position),
  'ToxicTraps': (position) => ToxicTrap(position: position),
};
