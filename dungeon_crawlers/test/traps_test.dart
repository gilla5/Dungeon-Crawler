import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/objects/spike_trap.dart';
import 'package:dungeon_crawlers/objects/toxic_trap.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;

// Pins what standing on a floor trap costs, how often, and how long the
// trap shows it has gone off.
void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  /// Whether [trap] is drawing [frame]: the same image, cut at the same
  /// place.
  bool shows(GameDecoration trap, Sprite frame) {
    final sprite = trap.sprite;
    return sprite != null &&
        identical(sprite.image, frame.image) &&
        sprite.srcPosition == frame.srcPosition;
  }

  /// The frame a trap shows while it is gone off.
  Future<Sprite?> raisedFrame(WidgetTester tester, GameDecoration trap) {
    return tester.runAsync(
      () => trap is SpikeTrap
          ? SpikeTrap.loadRaisedSprite()
          : MapAssetsManager.getFutureSprite(
              'night_vault/traps/toxic_green_frame_08.png',
            ),
    );
  }

  for (final (name, find) in <(String, GameDecoration Function(BonfireGame))>[
    ('spike trap', (game) => game.query<SpikeTrap>().first),
    ('toxic trap', (game) => game.query<ToxicTrap>().first),
  ]) {
    testWidgets('a $name feels for the hero on its own tile and no further', (
      tester,
    ) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      final trap = find(game);
      await pumpFrames(tester, 2);

      // Bonfire draws a decoration a little larger than asked, to hide the
      // seams between tiles; the part that feels for the hero must not grow
      // with it.
      final tile = Rect.fromCenter(
        center: trap.toAbsoluteRect().center,
        width: 24,
        height: 24,
      );
      final sensors = trap.children.query<ShapeHitbox>();
      expect(sensors, hasLength(1));
      final sensor = sensors.single.toAbsoluteRect();
      // Positions are 32-bit floats; a thousandth of a pixel is well inside
      // the half pixel the sensor used to reach past its tile.
      expect(sensor.left, closeTo(tile.left, 1e-3));
      expect(sensor.top, closeTo(tile.top, 1e-3));
      expect(sensor.width, closeTo(24, 1e-3));
      expect(sensor.height, closeTo(24, 1e-3));
    });

    testWidgets('a $name costs a hero squarely on it 5 a hit, at most every '
        '0.2 s, and shows itself gone off until 0.35 s after the last', (
      tester,
    ) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      for (final enemy in game.query<DungeonEnemy>().toList()) {
        enemy.removeFromParent();
      }
      final hero = heroOf(game);
      final start = hero.rectCollision.center.toVector2();
      final trap = find(game);
      await pumpFrames(tester, 2);

      await placeHero(tester, game, trap.toAbsoluteRect().center.toVector2());
      final body = hero.rectCollision;
      expect(body.width, lessThan(24));
      expect(body.height, lessThan(24));

      // About a second on the trap, a 16 ms frame at a time.
      final hits = <int>[];
      final costs = <double>[];
      var life = hero.life.value;
      for (var frame = 0; frame < 62; frame++) {
        await pumpFrames(tester);
        if (hero.life.value < life) {
          hits.add(frame);
          costs.add(life - hero.life.value);
          life = hero.life.value;
        }
      }
      expect(costs, isNotEmpty);
      expect(costs, everyElement(closeTo(5.0, 1e-9)));
      for (var i = 1; i < hits.length; i++) {
        expect(hits[i] - hits[i - 1], greaterThanOrEqualTo(12));
      }
      expect(hits.length, inInclusiveRange(4, 6));

      final raised = (await raisedFrame(tester, trap))!;
      expect(shows(trap, raised), isTrue, reason: 'not gone off');

      // Off the trap, straight after a hit.
      life = hero.life.value;
      for (var i = 0; i < 30 && hero.life.value == life; i++) {
        await pumpFrames(tester);
      }
      expect(hero.life.value, lessThan(life), reason: 'no hit to time from');
      await placeHero(tester, game, start);
      // placeHero ran five frames: 18 frames after the hit, 0.29 s.
      await pumpFrames(tester, 13);
      expect(shows(trap, raised), isTrue, reason: 'flat too soon');
      // 26 frames, 0.42 s.
      await pumpFrames(tester, 8);
      expect(shows(trap, raised), isFalse, reason: 'still raised');
    });
  }
}
