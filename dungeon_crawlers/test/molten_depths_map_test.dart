import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/maps/molten_depths_map.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/objects/vent_hazard.dart';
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
  testWidgets('Molten Depths map creates its vents, exit and pickups', (
    tester,
  ) async {
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(moltenDepthsMapAsset),
        onError: null,
        objectsBuilder: moltenDepthsObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
      ).build(),
    );

    final components = data!.components ?? [];

    final vents = components.whereType<VentHazard>().toList();
    expect(vents, hasLength(36));
    // Neighbouring columns of the vent hall erupt half a cycle apart.
    double offsetAt(int tileX) =>
        vents.firstWhere((v) => (v.center.x / 24).floor() == tileX).phaseOffset;
    expect((offsetAt(12) - offsetAt(16)).abs(), VentHazard.cycleTime / 2);
    expect(offsetAt(12), offsetAt(20));

    final exits = components.whereType<LevelExit>();
    expect(
      // Bonfire pads decorations by a fraction of a pixel, so compare tiles.
      exits.map((e) => (e.center / 24)..floor()),
      unorderedEquals([Vector2(31, 5), Vector2(32, 5)]),
    );

    final pickups = components.whereType<ItemPickup>();
    expect(
      pickups
          .where((p) => p.item == healthPotion)
          .map((p) => (p.center / 24)..floor()),
      unorderedEquals([Vector2(8, 41), Vector2(32, 18)]),
    );
    expect(
      pickups
          .where((p) => p.item == emberBlade)
          .map((p) => (p.center / 24)..floor()),
      [Vector2(15, 27)],
    );
  });

  testWidgets('Molten Depths wall torches and banners do not block', (
    tester,
  ) async {
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(moltenDepthsMapAsset),
        onError: null,
        objectsBuilder: moltenDepthsObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
      ).build(),
    );
    final tiles = data!.map.layers.expand((layer) => layer.tiles).toList();

    final wallDecor = tiles.where((t) => _wallDecorIds.contains(_tileId(t)));
    expect(wallDecor, hasLength(24), reason: 'all still drawn');
    expect(wallDecor.where((t) => t.collisions != null), isEmpty);

    final furniture = tiles.where((t) => _furnitureIds.contains(_tileId(t)));
    expect(furniture, hasLength(24));
    expect(furniture.where((t) => t.collisions == null), isEmpty);
  });
}
