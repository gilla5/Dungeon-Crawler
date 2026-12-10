import 'enemy_type.dart';

/// One enemy of [type] standing on map tile ([tileX], [tileY]) when a level
/// starts.
class EnemySpawn {
  const EnemySpawn(this.type, this.tileX, this.tileY);

  final EnemyType type;
  final int tileX;
  final int tileY;

  /// The middle of the tile, in world pixels, for tiles [tileSize] wide.
  /// The enemy's body is centred on it.
  double centreX(double tileSize) => tileX * tileSize + tileSize / 2;
  double centreY(double tileSize) => tileY * tileSize + tileSize / 2;
}

// Enemies are placed from these lists, not from map layers: the Molten
// Depths map is generated and both maps are pinned by tests. Every tile is
// open floor with clear floor all round it, away from traps, pickups and
// the exit; test/enemy_spawns_test.dart checks them against the map files.
//
// Both routes run one way from the start to the exit, so each list is in
// the order the player meets them: the weak near the start, the tough near
// the exit.

/// The Night Vault. The potion room, around tile (25, 88), is left empty,
/// and so is the great hall, which is the Vault Keeper's.
const nightVaultEnemySpawns = [
  // The first trap room, the corridor past the potion room, and the
  // second trap room.
  EnemySpawn(bloodCrawler, 30, 75),
  EnemySpawn(bloodCrawler, 26, 96),
  EnemySpawn(bloodCrawler, 22, 101),
  EnemySpawn(bloodCrawler, 31, 106),
  // The south gallery and the two rooms up the east side.
  EnemySpawn(vaultSentry, 38, 116),
  EnemySpawn(vaultSentry, 47, 116),
  EnemySpawn(vaultSentry, 50, 101),
  EnemySpawn(vaultSentry, 54, 88),
  // The last trap room before the long corridor, the second brute at its
  // far end.
  EnemySpawn(orcBrute, 50, 75),
  EnemySpawn(vaultSentry, 59, 75),
  EnemySpawn(orcBrute, 54, 73),
  // The great hall at the top belongs to the boss: see `vaultKeeper`. Its
  // two sentries are the ones the Keeper calls in.
];

/// The Molten Depths. The forge room at the end of it belongs to the boss,
/// which stands in the middle, around tile (31, 12), and calls in its own
/// help: see `forgeWarden`. Nothing else starts in there, so that the hero
/// meets the boss alone and is not fighting three at once from the door.
const moltenDepthsEnemySpawns = [
  // The two lava halls.
  EnemySpawn(bloodCrawler, 35, 62),
  EnemySpawn(bloodCrawler, 30, 62),
  EnemySpawn(bloodCrawler, 37, 55),
  EnemySpawn(vaultSentry, 45, 55),
  // The vent hall, from its entrance to the corridor out.
  EnemySpawn(vaultSentry, 42, 45),
  EnemySpawn(orcBrute, 26, 46),
  EnemySpawn(vaultSentry, 14, 46),
  EnemySpawn(orcBrute, 7, 46),
];
