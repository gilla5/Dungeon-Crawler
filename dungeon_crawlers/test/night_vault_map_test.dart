import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/maps/night_vault_map.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/objects/spike_trap.dart';
import 'package:dungeon_crawlers/objects/toxic_trap.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tile ids of the decorations that hang on a wall: the torch and the three
/// banners. They sit on the walkable wall-face row and must not block.
const _wallDecorIds = {0, 2, 3, 4};

/// Tile ids of the furniture: bookcases, pillars, chests, crates, barrels
/// and so on. These stand on the floor and are solid.
const _furnitureIds = {1, 5, 6, 7, 12, 13, 14, 15, 16, 17};

/// The spritesheet is 8 tiles wide.
int _tileId(Tile tile) =>
    (tile.sprite!.position.y * 8 + tile.sprite!.position.x).toInt();

void main() {
  testWidgets('Night Vault map creates its traps, exit and potion', (
    tester,
  ) async {
    // Runs Bonfire's own builder over the real map JSON with the real
    // objectsBuilder, so a key that matches no layer shows up as a count of 0.
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
        onError: null,
        objectsBuilder: nightVaultObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
      ).build(),
    );

    final components = data!.components ?? [];
    expect(components.whereType<SpikeTrap>(), hasLength(32));
    expect(components.whereType<ToxicTrap>(), hasLength(8));

    final exits = components.whereType<LevelExit>();
    expect(
      // Bonfire pads decorations by a fraction of a pixel, so compare tiles.
      exits.map((e) => (e.center / 24)..floor()),
      unorderedEquals([Vector2(54, 11), Vector2(55, 11)]),
    );

    final pickups = components.whereType<ItemPickup>().toList();
    expect(pickups, hasLength(1));
    expect(pickups.single.item, healthPotion);
    expect((pickups.single.center / 24)..floor(), Vector2(25, 88));
  });

  testWidgets('Night Vault wall torches and banners do not block', (
    tester,
  ) async {
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
        onError: null,
        objectsBuilder: nightVaultObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
      ).build(),
    );
    final tiles = data!.map.layers.expand((layer) => layer.tiles).toList();

    final wallDecor = tiles.where((t) => _wallDecorIds.contains(_tileId(t)));
    expect(wallDecor, hasLength(22), reason: 'all still drawn');
    expect(wallDecor.where((t) => t.collisions != null), isEmpty);

    final furniture = tiles.where((t) => _furnitureIds.contains(_tileId(t)));
    expect(furniture, hasLength(112));
    expect(furniture.where((t) => t.collisions == null), isEmpty);
  });
}
