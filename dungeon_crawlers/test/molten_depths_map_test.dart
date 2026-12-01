import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/maps/molten_depths_map.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/objects/vent_hazard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Molten Depths map creates its vents, exit and pickups', (tester) async {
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
    double offsetAt(int tileX) => vents
        .firstWhere((v) => (v.center.x / 24).floor() == tileX)
        .phaseOffset;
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
}
