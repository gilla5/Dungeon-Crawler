import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/maps/molten_depths_map.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Molten Depths map creates its exit', (tester) async {
    final data = await tester.runAsync(
      () => SpritefusionWorldBuilder(
        WorldMapReader.fromAsset<SpritefusionMap>(moltenDepthsMapAsset),
        onError: null,
        objectsBuilder: moltenDepthsObjectsBuilder(onExit: () {}),
      ).build(),
    );

    final exits = (data!.components ?? []).whereType<LevelExit>();
    expect(
      // Bonfire pads decorations by a fraction of a pixel, so compare tiles.
      exits.map((e) => (e.center / 24)..floor()),
      unorderedEquals([Vector2(31, 5), Vector2(32, 5)]),
    );
  });
}
