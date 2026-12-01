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

void main() {
  testWidgets('Night Vault map creates its traps, exit and potion', (tester) async {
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
}
