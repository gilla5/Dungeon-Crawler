import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/effects/slash_effect.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

/// One of the four characters drawn from idle-and-walk sheets only: it has
/// no animation for an attack, a guard or being hit.
final _soldier = playableCharacters.firstWhere((c) => c.name == 'Soldier');

/// A frame of the test clock, in seconds.
const _frame = 0.016;

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  void steer(HeroPlayer hero, JoystickMoveDirectional directional) {
    hero.onJoystickChangeDirectional(
      JoystickDirectionalEvent(directional: directional),
    );
  }

  /// What a hit of 20 costs the hero: 20, or 10 behind a guard.
  double costOfHit(HeroPlayer hero) {
    final before = hero.life.value;
    hero.life.handleAttack(AttackOriginEnum.WORLD, 20, 'test');
    return before - hero.life.value;
  }

  /// Presses attack on every one of [frames] frames and counts the blows
  /// that landed in the world. [eachFrame] runs before each press.
  Future<int> blowsWhileMashing(
    WidgetTester tester,
    BonfireGame game,
    int frames, {
    void Function(int frame)? eachFrame,
  }) async {
    final blows = <DamageHitbox>{};
    for (var i = 0; i < frames; i++) {
      eachFrame?.call(i);
      heroOf(game).execAttack();
      await runFrames(tester, 1);
      blows.addAll(game.world.children.whereType<DamageHitbox>());
    }
    return blows.length;
  }

  test('the frames below are counted against these timings', () {
    expect(HeroCombat.attackCooldown, 0.45);
    expect(HeroCombat.defendWindow, 0.6);
  });

  group('the attack cooldown', () {
    for (final character in [defaultPlayableCharacter, _soldier]) {
      testWidgets('lets the ${character.name} land one blow, however fast '
          'the button is pressed', (tester) async {
        final game = await pumpGamePage(tester, character: character);

        // 28 frames is just under the cooldown.
        expect(await blowsWhileMashing(tester, game, 28), 1);
      });

      testWidgets('lets the ${character.name} strike again once it is over', (
        tester,
      ) async {
        final game = await pumpGamePage(tester, character: character);

        // A little over a second: blows start at 0 s, 0.46 s and 0.93 s.
        final frames = (1.02 / _frame).round();
        expect(await blowsWhileMashing(tester, game, frames), 3);
      });
    }

    testWidgets('is not cut short by turning about', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);

      // Every change of direction used to end the knight's swing, and with
      // it the wait for the next one.
      final blows = await blowsWhileMashing(
        tester,
        game,
        28,
        eachFrame: (i) {
          if (i % 4 != 0) return;
          steer(
            hero,
            (i ~/ 4).isEven
                ? JoystickMoveDirectional.MOVE_LEFT
                : JoystickMoveDirectional.MOVE_RIGHT,
          );
        },
      );

      expect(blows, 1);
    });
  });

  group('the guard', () {
    for (final character in [defaultPlayableCharacter, _soldier]) {
      testWidgets('of the ${character.name} holds for its whole window while '
          'the hero walks, stops and turns', (tester) async {
        final game = await pumpGamePage(tester, character: character);
        final hero = heroOf(game);

        hero.execDefend();
        steer(hero, JoystickMoveDirectional.MOVE_RIGHT);
        await runFrames(tester, 10);
        steer(hero, JoystickMoveDirectional.IDLE);
        await runFrames(tester, 5);
        steer(hero, JoystickMoveDirectional.MOVE_LEFT);
        await runFrames(tester, 10);
        steer(hero, JoystickMoveDirectional.IDLE);

        // 25 frames in: 0.4 s of the 0.6 s.
        expect(costOfHit(hero), 10);
        // A hit does not use the guard up.
        expect(costOfHit(hero), 10);
      });

      testWidgets('of the ${character.name} drops when its window is over', (
        tester,
      ) async {
        final game = await pumpGamePage(tester, character: character);
        final hero = heroOf(game);

        hero.execDefend();
        await runFrames(tester, 35);
        expect(costOfHit(hero), 10, reason: '0.56 s in');

        await runFrames(tester, 5);
        expect(costOfHit(hero), 20, reason: '0.64 s in');
      });
    }

    for (final character in [defaultPlayableCharacter, _soldier]) {
      testWidgets('of the ${character.name} shows as a tint for its whole '
          'window, whatever the hero does meanwhile', (tester) async {
        final game = await pumpGamePage(tester, character: character);
        final hero = heroOf(game);
        expect(hero.paint.colorFilter, isNull);

        hero.execDefend();
        await runFrames(tester, 2);
        expect(hero.paint.colorFilter, isNotNull);

        // Walking, stopping and turning each end the knight's guard
        // animation early, though its guard is still up.
        steer(hero, JoystickMoveDirectional.MOVE_LEFT);
        await runFrames(tester, 8);
        steer(hero, JoystickMoveDirectional.IDLE);
        await runFrames(tester, 8);
        expect(hero.paint.colorFilter, isNotNull);

        // So does being hit: its hurt animation takes the guard's place. On
        // a character with no hurt animation the flash of the hit covers
        // the tint for a moment, so look once that is over.
        expect(costOfHit(hero), 10);
        await runFrames(tester, 10);
        expect(hero.paint.colorFilter, isNotNull, reason: '0.45 s in');

        // The window is 0.6 s.
        await runFrames(tester, 14);
        expect(hero.paint.colorFilter, isNull, reason: '0.67 s in');
        expect(costOfHit(hero), 20);
      });
    }

    testWidgets('cannot be raised again at once', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);

      hero.execDefend();
      await runFrames(tester, 40);
      hero.execDefend();
      expect(costOfHit(hero), 20, reason: 'still recovering');

      // The recovery is 0.4 s.
      await runFrames(tester, 26);
      hero.execDefend();
      expect(costOfHit(hero), 10);
    });

    testWidgets('does not run down while the game is paused', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);

      hero.execDefend();
      game.pauseEngine();
      await runFrames(tester, 80);
      game.resumeEngine();
      await runFrames(tester, 10);

      expect(costOfHit(hero), 10);
    });
  });

  group('a hero with no attack or guard animation', () {
    testWidgets('draws the arc of its blow in front of it', (tester) async {
      final game = await pumpGamePage(tester, character: _soldier);
      final hero = heroOf(game);
      Iterable<SlashEffect> arcs() {
        return game.world.children.whereType<SlashEffect>();
      }

      expect(arcs(), isEmpty);
      hero.execAttack();
      await runFrames(tester, 3);

      // The hero starts facing right.
      expect(arcs(), hasLength(1));
      expect(arcs().single.position.x, greaterThan(hero.rectCollision.right));
      expect(
        arcs().single.position.y,
        closeTo(hero.rectCollision.center.dy, 0.01),
      );

      // It is gone well before the next blow.
      await runFrames(tester, 12);
      expect(arcs(), isEmpty);
    });

    testWidgets('draws the arc on the side it is walking towards', (
      tester,
    ) async {
      final game = await pumpGamePage(tester, character: _soldier);
      final hero = heroOf(game);

      steer(hero, JoystickMoveDirectional.MOVE_LEFT);
      await runFrames(tester, 5);
      hero.execAttack();
      await runFrames(tester, 3);
      steer(hero, JoystickMoveDirectional.IDLE);

      final arc = game.world.children.whereType<SlashEffect>().single;
      expect(arc.position.x, lessThan(hero.rectCollision.left));
    });

    testWidgets('flashes when it is hit', (tester) async {
      final game = await pumpGamePage(tester, character: _soldier);
      final hero = heroOf(game);

      hero.life.handleAttack(AttackOriginEnum.WORLD, 5, 'test');
      await runFrames(tester, 2);
      expect(hero.paint.colorFilter, isNotNull);

      await runFrames(tester, 10);
      expect(hero.paint.colorFilter, isNull);
    });
  });

  testWidgets('the knight has animations for a blow and for being hit, so it '
      'draws no arc and does not flash', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    var arcSeen = false;
    var tinted = false;

    hero.execAttack();
    hero.life.handleAttack(AttackOriginEnum.WORLD, 5, 'test');
    for (var i = 0; i < 30; i++) {
      await runFrames(tester, 1);
      arcSeen =
          arcSeen || game.world.children.whereType<SlashEffect>().isNotEmpty;
      tinted = tinted || hero.paint.colorFilter != null;
    }

    expect(arcSeen, isFalse);
    expect(tinted, isFalse);
  });
}
