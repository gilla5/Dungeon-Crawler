import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  // The characters are drawn in frames of different sizes. What they collide
  // with must not depend on that: every one is the same square, a little
  // under one 24 px tile so that it fits a one-tile gap.
  const side = 23.52;

  for (final character in playableCharacters) {
    testWidgets('${character.name} collides as a square just under one tile', (
      tester,
    ) async {
      final game = await pumpGamePage(tester, character: character);
      final hero = heroOf(game);

      final box = hero.rectCollision;
      expect(box.width, closeTo(side, 0.001));
      expect(box.height, closeTo(side, 0.001));

      final sprite = hero.toAbsoluteRect();
      expect(box.center.dx, closeTo(sprite.center.dx, 0.001));
      expect(box.center.dy, closeTo(sprite.center.dy, 0.001));
    });
  }
}
