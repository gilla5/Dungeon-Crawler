import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/maps/night_vault_map.dart';
import 'package:dungeon_crawlers/objects/spike_trap.dart';
import 'package:dungeon_crawlers/objects/toxic_trap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Night Vault map creates its trap components', (tester) async {
    // Runs Bonfire's own builder over the real map JSON with the real
    // objectsBuilder, so a key that matches no layer shows up as a count of 0.
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(nightVaultMapAsset),
        onError: null,
        objectsBuilder: nightVaultObjectsBuilder,
      ).build(),
    );

    final components = data!.components ?? [];
    expect(components.whereType<SpikeTrap>(), hasLength(32));
    expect(components.whereType<ToxicTrap>(), hasLength(8));
  });
}
