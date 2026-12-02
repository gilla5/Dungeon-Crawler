import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  void kill(HeroPlayer hero) {
    hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    expect(hero.isDead, isTrue);
  }

  void steer(HeroPlayer hero, JoystickMoveDirectional directional) {
    hero.onJoystickChangeDirectional(
      JoystickDirectionalEvent(directional: directional),
    );
  }

  /// Runs [frames] frames and reports whether a melee hit was in the world
  /// during any of them.
  Future<bool> meleeHitSeen(
    WidgetTester tester,
    BonfireGame game,
    int frames,
  ) async {
    var seen = false;
    for (var i = 0; i < frames; i++) {
      await runFrames(tester, 1);
      seen = seen || game.world.children.whereType<DamageHitbox>().isNotEmpty;
    }
    return seen;
  }

  testWidgets('a hero who dies while moving stops', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    final start = hero.position.clone();

    steer(hero, JoystickMoveDirectional.MOVE_RIGHT);
    await runFrames(tester, 5);
    expect(hero.position.x, greaterThan(start.x), reason: 'the hero can move');

    kill(hero);
    final whereItDied = hero.position.clone();
    await runFrames(tester, 10);

    expect(hero.position, whereItDied);
  });

  testWidgets('a dead hero ignores movement input', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    kill(hero);
    final whereItDied = hero.position.clone();
    steer(hero, JoystickMoveDirectional.MOVE_LEFT);
    await runFrames(tester, 10);

    expect(hero.position, whereItDied);
  });

  testWidgets('a living hero strikes when attacking', (tester) async {
    final game = await pumpGamePage(tester);

    heroOf(game).execAttack();

    expect(await meleeHitSeen(tester, game, 40), isTrue);
  });

  testWidgets('an attack still starting when the hero dies does not strike', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    // The attack waits for its animation to load; the hero dies meanwhile.
    hero.execAttack();
    kill(hero);

    expect(await meleeHitSeen(tester, game, 40), isFalse);
  });
}
