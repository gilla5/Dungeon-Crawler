import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/enemies/boss_brain.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/enemies/enemy_brain.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;
const _moltenDepths = 1;

/// One frame more than the hero's cooldown between blows.
final _cooldownFrames = (HeroCombat.attackCooldown / 0.016).ceil() + 1;

/// The game plays through a [RecordingAudio] here, which the harness puts
/// in place for every page it shows: these tests say what was asked of it.
/// What any of it sounds like, no test can say.
void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  /// Has the hero strike and runs the game until the blow has landed on
  /// [enemy]. The knight's swing has to be decoded the first time.
  Future<void> strike(
    WidgetTester tester,
    BonfireGame game,
    SimpleEnemy enemy,
  ) async {
    final before = enemy.life.value;
    await tester.tap(touchButton('Attack'));
    for (var i = 0; i < 60 && enemy.life.value == before; i++) {
      await runFrames(tester, 1);
    }
    expect(enemy.life.value, lessThan(before), reason: 'the blow missed');
  }

  /// Kills [enemy] outright, as a blow from the hero would.
  void kill(SimpleEnemy enemy) {
    enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
  }

  /// Kills the hero and runs the game until YOU DIED is up.
  Future<void> die(WidgetTester tester, BonfireGame game) async {
    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 12);
    for (var i = 0; i < 200 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await pumpFrames(tester);
    }
    expect(find.text('YOU DIED'), findsOneWidget);
  }

  group('the hero\'s attack', () {
    testWidgets('sounds a swing as it starts and a hit as it lands', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      // On the hero's right, where a hero faces at the start, and too
      // tough to die of one blow.
      final enemy = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(34, 0),
      );
      expect(audio.played, isEmpty);

      await tester.tap(touchButton('Attack'));
      // At the press, before the swing has even been drawn.
      expect(audio.sounds, [Sfx.swordSwing]);

      final before = enemy.life.value;
      for (var i = 0; i < 60 && enemy.life.value == before; i++) {
        await runFrames(tester, 1);
      }
      expect(enemy.life.value, lessThan(before), reason: 'the blow missed');
      expect(enemy.isDead, isFalse);

      expect(audio.count(Sfx.swordSwing), 1);
      expect(audio.count(Sfx.hit), 1);
      expect(audio.count(Sfx.enemyDeath), 0);
      expect(
        audio.sounds.indexOf(Sfx.swordSwing),
        lessThan(audio.sounds.indexOf(Sfx.hit)),
      );
    });

    testWidgets('refused by the cooldown sounds nothing, and sounds again '
        'once it is allowed', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final hero = heroOf(game);

      await tester.tap(touchButton('Attack'));
      await runFrames(tester, 3);
      await tester.tap(touchButton('Attack'));
      hero.execAttack();
      await runFrames(tester, 3);
      expect(audio.sounds, [Sfx.swordSwing]);

      await runFrames(tester, _cooldownFrames);
      await tester.tap(touchButton('Attack'));
      expect(audio.sounds, [Sfx.swordSwing, Sfx.swordSwing]);
      // The swing is drawn from a sheet that takes a moment to decode.
      await runFrames(tester, 30);
    });

    testWidgets('that misses sounds the swing and no hit', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);

      await tester.tap(touchButton('Attack'));
      await runFrames(tester, 60);

      expect(audio.sounds, [Sfx.swordSwing]);
      expect(currentGame(tester), same(game));
    });

    testWidgets('that lands on two enemies at once sounds one hit', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final upper = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(30, -14),
      );
      final lower = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(30, 14),
      );

      await strike(tester, game, upper);
      await pumpFrames(tester, 2);

      expect(upper.life.value, lessThan(orcBrute.maxLife));
      expect(lower.life.value, lessThan(orcBrute.maxLife));
      expect(audio.count(Sfx.hit), 1);
    });

    testWidgets('does not sound a hit for what else hurts an enemy', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final enemy = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(-100, 0),
      );

      enemy.life.handleAttack(AttackOriginEnum.WORLD, 5, 'test');
      await pumpFrames(tester, 2);

      expect(enemy.life.value, orcBrute.maxLife - 5);
      expect(audio.count(Sfx.hit), 0);
    });
  });

  group('an enemy', () {
    testWidgets('that dies sounds its death, once', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final enemy = await addEnemy(tester, game, offset: Vector2(-100, 0));

      kill(enemy);
      await pumpFrames(tester, 40);

      expect(enemy.isDead, isTrue);
      expect(audio.sounds, [Sfx.hit, Sfx.enemyDeath]);
    });

    testWidgets('that strikes the hero sounds the hero\'s hurt as the blow '
        'lands, and not during the warning', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(30, 0));

      for (var i = 0; i < 120 && enemy.brain.state != EnemyState.windUp; i++) {
        await pumpFrames(tester);
      }
      await pumpFrames(tester, 10);
      expect(enemy.brain.state, EnemyState.windUp);
      expect(audio.played, isEmpty);

      for (var i = 0; i < 120 && enemy.brain.state != EnemyState.strike; i++) {
        await pumpFrames(tester);
      }
      expect(hero.life.value, 100 - vaultSentry.damage);
      expect(audio.sounds, [Sfx.playerHurt]);
    });

    testWidgets('whose strike lands on a raised guard still sounds the '
        'hurt', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(30, 0));

      for (var i = 0; i < 120 && enemy.brain.state != EnemyState.windUp; i++) {
        await pumpFrames(tester);
      }
      await tester.tap(touchButton('Defend'));
      for (var i = 0; i < 120 && enemy.brain.state != EnemyState.strike; i++) {
        await pumpFrames(tester);
      }

      expect(hero.life.value, 100 - vaultSentry.damage / 2);
      expect(audio.sounds, [Sfx.playerHurt]);
    });
  });

  testWidgets('picking an item up sounds the pickup, once', (tester) async {
    final game = await pumpGamePage(tester);
    final audio = audioOf(tester);
    final pickup = game.query<ItemPickup>().firstWhere(
      (p) => p.item == healthPotion,
    );

    await placeHero(tester, game, pickup.rectCollision.center.toVector2());
    for (var i = 0; i < 60 && pickup.isMounted; i++) {
      await pumpFrames(tester);
    }
    await pumpFrames(tester, 10);

    expect(pickup.isMounted, isFalse, reason: 'it was not taken');
    expect(find.text('Picked up ${healthPotion.name}'), findsOneWidget);
    expect(audio.count(Sfx.pickup), 1);
  });

  testWidgets('a level gained sounds the level-up; a kill that gains none '
      'does not', (tester) async {
    final game = await pumpGamePage(
      tester,
      startingProgress: const ProgressSnapshot(xp: 40),
    );
    final audio = audioOf(tester);
    DungeonEnemy oneOf(EnemyType type) {
      return enemiesOf(game).firstWhere((enemy) => enemy.type == type);
    }

    kill(oneOf(bloodCrawler));
    await pumpFrames(tester, 3);
    expect(find.text('LV 2'), findsOneWidget);
    expect(audio.count(Sfx.levelUp), 1);

    // Long enough after that this one would be heard if it were asked for.
    await pumpFrames(tester, 60);
    kill(oneOf(bloodCrawler));
    await pumpFrames(tester, 3);
    expect(find.text('LV 2'), findsOneWidget);
    expect(audio.count(Sfx.levelUp), 1);
    expect(audio.count(Sfx.enemyDeath), 2);
  });

  group('the boss', () {
    /// Stands the hero in the forge room close to the boss and runs the
    /// game until the fight is on.
    Future<DungeonBoss> startFight(
      WidgetTester tester,
      BonfireGame game,
    ) async {
      final boss = bossOf(game);
      await placeHero(
        tester,
        game,
        Vector2(forgeWarden.spawnX - 50, forgeWarden.spawnY - 16),
      );
      for (var i = 0; i < 30 && !boss.brain.hasEngaged; i++) {
        await pumpFrames(tester);
      }
      expect(boss.brain.hasEngaged, isTrue, reason: 'the boss did not notice');
      return boss;
    }

    Future<void> runUntil(
      WidgetTester tester,
      DungeonBoss boss,
      BossState state,
    ) async {
      for (var i = 0; i < 600 && boss.brain.state != state; i++) {
        await pumpFrames(tester);
      }
      expect(boss.brain.state, state);
    }

    testWidgets('sounds its slam as it lands, and not at the warning', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game);

      await runUntil(tester, boss, BossState.slamWarning);
      await pumpFrames(tester, 30);
      expect(boss.brain.state, BossState.slamWarning);
      expect(audio.count(Sfx.bossSlam), 0);

      final before = hero.life.value;
      final hurts = audio.count(Sfx.playerHurt);
      await runUntil(tester, boss, BossState.recover);
      expect(audio.count(Sfx.bossSlam), 1);
      // It caught the hero, who is heard as well.
      expect(hero.life.value, before - forgeWarden.slamDamage);
      expect(audio.count(Sfx.playerHurt), hurts + 1);

      await pumpFrames(tester, 20);
      expect(audio.count(Sfx.bossSlam), 1, reason: 'once a slam');
    });

    testWidgets('sounds a hit when the hero\'s blow lands on it and a '
        'death when it dies', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final boss = await startFight(tester, game);

      await strike(tester, game, boss);
      expect(audio.count(Sfx.hit), 1);
      expect(audio.count(Sfx.enemyDeath), 0);

      await pumpFrames(tester, 10);
      kill(boss);
      await pumpFrames(tester, 3);
      expect(boss.isDead, isTrue);
      expect(audio.count(Sfx.hit), 2);
      expect(audio.count(Sfx.enemyDeath), 1);
    });
  });

  group('the ambience', () {
    testWidgets('starts with the dungeon, at its share of the master '
        'volume, and effects are not held up waiting for it', (tester) async {
      await pumpGamePage(tester);
      final audio = audioOf(tester);

      expect(audio.ambience, closeTo(0.8 * 0.35, 1e-9));
      expect(audio.orders, ['loop 0.28']);
      expect(audio.ambienceHeard, isTrue);
    });

    testWidgets('is already asked for while the level is still loading', (
      tester,
    ) async {
      await pumpGamePage(
        tester,
        whileLoading: () async {
          expect(audioOf(tester).ambience, closeTo(0.28, 1e-9));
        },
      );
    });

    testWidgets('plays on through a change of level', (tester) async {
      final vault = await pumpGamePage(tester, levelIndex: _nightVault);
      final audio = audioOf(tester);

      vault.query<LevelExit>().first.onExit();
      await waitForNewGame(tester, after: vault, levelIndex: _moltenDepths);

      expect(audio.orders, ['loop 0.28']);
      expect(audio.ambienceHeard, isTrue);
      expect(audio.count(Sfx.victory), 0);
    });

    testWidgets('plays on behind the pause menu and the dialogs', (
      tester,
    ) async {
      await pumpGamePage(tester);
      final audio = audioOf(tester);

      await tester.tap(find.byTooltip('Pause'));
      await runFrames(tester, 20);
      await tester.tap(find.text('SETTINGS'));
      await runFrames(tester, 20);

      expect(audio.orders, ['loop 0.28']);
      expect(audio.ambienceHeard, isTrue);
    });

    testWidgets('stops for YOU DIED, which sounds the defeat, and starts '
        'again with TRY AGAIN', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);

      await die(tester, game);
      expect(audio.ambience, isNull);
      expect(audio.count(Sfx.defeat), 1);
      expect(audio.sounds.last, Sfx.defeat);
      expect(audio.count(Sfx.playerHurt), 1, reason: 'the blow that killed');

      await tester.tap(find.text('TRY AGAIN'));
      await waitForNewGame(tester, after: game);
      expect(audio.ambience, closeTo(0.28, 1e-9));
      expect(audio.orders, ['loop 0.28', 'stop', 'loop 0.28']);
      expect(audio.count(Sfx.defeat), 1);
    });

    testWidgets('stops for VICTORY, which sounds the fanfare, once', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);

      game.query<LevelExit>().first.onExit();
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);
      expect(audio.ambience, isNull);
      expect(audio.sounds, [Sfx.victory]);

      // A second exit tile, and a death reported after the win.
      game.query<LevelExit>().first.onExit();
      heroOf(game).onDeath!();
      await runFrames(tester, 20);
      expect(audio.sounds, [Sfx.victory]);

      await tester.tap(find.text('MAIN MENU'));
      await pumpFrames(tester, 40);
      expect(find.text('PLAY'), findsOneWidget);
      expect(audio.ambience, isNull);
      expect(audio.orders, ['loop 0.28', 'stop']);
    });

    testWidgets('stops when the player leaves for the menu', (tester) async {
      await pumpGamePage(tester);
      final audio = audioOf(tester);

      await tester.tap(find.byTooltip('Pause'));
      await runFrames(tester, 20);
      await tester.tap(find.text('QUIT TO MENU'));
      await runFrames(tester, 20);
      expect(audio.ambienceHeard, isTrue, reason: 'only asked so far');
      await tester.tap(find.text('LEAVE'));
      await pumpFrames(tester, 40);

      expect(find.byType(GamePage), findsNothing);
      expect(audio.ambience, isNull);
      expect(audio.orders, ['loop 0.28', 'stop']);
    });
  });

  group('the volume', () {
    testWidgets('of the ambience and of every effect is what the settings '
        'in force as the dungeon starts make it', (tester) async {
      settings.update(const GameSettings(masterVolume: 0.5, sfxVolume: 0.4));
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);

      heroOf(game).execAttack();
      await runFrames(tester, 30);

      expect(audio.ambience, closeTo(0.5 * 0.35, 1e-9));
      expect(audio.played.single.sfx, Sfx.swordSwing);
      expect(audio.played.single.volume, closeTo(0.2, 1e-9));
    });

    testWidgets('follows the settings as they change: the ambience at '
        'once, effects from the next one', (tester) async {
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final hero = heroOf(game);
      hero.execAttack();
      expect(audio.played.last.volume, closeTo(0.64, 1e-9));

      settings.update(settings.value.copyWith(masterVolume: 1, sfxVolume: 0.5));
      expect(audio.ambience, 0.35);
      await runFrames(tester, _cooldownFrames);
      hero.execAttack();
      expect(audio.played, hasLength(2));
      expect(audio.played.last.volume, 0.5);
      expect(currentGame(tester), same(game), reason: 'the level restarted');
      // The swing is drawn from a sheet that takes a moment to decode.
      await runFrames(tester, 30);
    });

    testWidgets('follows SAVE & CLOSE in the settings dialog, and not the '
        'sliders before that', (tester) async {
      await pumpGamePage(tester);
      final audio = audioOf(tester);
      await tester.tap(find.byTooltip('Game Settings'));
      await runFrames(tester, 20);
      await tester.tap(find.text('AUDIO'));
      await runFrames(tester, 20);

      // The far left of the master slider: 0%.
      final master = tester.getRect(find.byType(Slider).first);
      await tester.tapAt(master.centerLeft + const Offset(2, 0));
      await runFrames(tester, 5);
      expect(find.text('0%'), findsOneWidget);
      expect(audio.ambience, closeTo(0.28, 1e-9), reason: 'not saved yet');

      await tester.tap(find.text('SAVE & CLOSE'));
      await runFrames(tester, 20);
      expect(settings.value.masterVolume, 0);
      expect(audio.ambience, isNull);
      expect(audio.orders, ['loop 0.28', 'stop']);
    });

    testWidgets('at 0 for effects asks for no effect at all, and leaves '
        'the ambience playing', (tester) async {
      settings.update(const GameSettings(sfxVolume: 0));
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);
      final enemy = await addEnemy(tester, game, offset: Vector2(34, 0));

      await strike(tester, game, enemy);
      kill(enemy);
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 5, 'test');
      await pumpFrames(tester, 5);

      expect(audio.played, isEmpty);
      expect(audio.ambience, closeTo(0.28, 1e-9));
    });

    testWidgets('at 0 for the master asks for nothing at all, the ambience '
        'included, even at the end of the run', (tester) async {
      settings.update(const GameSettings(masterVolume: 0));
      final game = await pumpGamePage(tester);
      final audio = audioOf(tester);

      heroOf(game).execAttack();
      await runFrames(tester, 30);
      await die(tester, game);
      await tester.tap(find.text('TRY AGAIN'));
      await waitForNewGame(tester, after: game);

      expect(audio.played, isEmpty);
      expect(audio.orders, isEmpty);
      expect(audio.ambience, isNull);
    });
  });

  group('when the app goes to the background', () {
    /// The state of the app outlives a test.
    void comeBackWhenDone(WidgetTester tester) {
      addTearDown(() {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      });
    }

    void leaveApp(WidgetTester tester) {
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    void comeBack(WidgetTester tester) {
      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    testWidgets('during play, everything is silenced, and the ambience '
        'carries on when the player comes back, behind the pause menu', (
      tester,
    ) async {
      comeBackWhenDone(tester);
      addTearDown(() => gameSaves = GameSaves(MemorySaveStore()));
      // Through the whole app, as a player comes to a dungeon.
      await pumpApp(
        tester,
        saveStore: MemorySaveStore({
          GameSaves.runKey: const RunSave(
            heroId: 'orc',
            dungeonIndex: _moltenDepths,
          ).encode(),
        }),
      );
      final audio = audioOf(tester);
      await tester.tap(find.text('CONTINUE'));
      await pumpFrames(tester, 40);
      final game = await waitForLevel(tester, _moltenDepths);
      expect(audio.ambienceHeard, isTrue);

      leaveApp(tester);
      await tester.pump();
      expect(audio.paused, isTrue);
      expect(audio.ambienceHeard, isFalse);
      expect(audio.orders, ['loop 0.28', 'pause']);
      // Nothing is asked for from the background.
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 5, 'test');
      expect(audio.played, isEmpty);

      comeBack(tester);
      await runFrames(tester, 20);
      expect(audio.paused, isFalse);
      expect(audio.ambienceHeard, isTrue);
      expect(audio.ambience, closeTo(0.28, 1e-9));
      expect(audio.orders, ['loop 0.28', 'pause', 'resume']);
      expect(find.text('PAUSED'), findsOneWidget);
      expect(game.paused, isTrue);
    });

    testWidgets('from the menus, everything is silenced all the same, and '
        'no ambience starts on the way back', (tester) async {
      comeBackWhenDone(tester);
      await pumpApp(tester, saveStore: MemorySaveStore());
      final audio = audioOf(tester);

      leaveApp(tester);
      await tester.pump();
      expect(audio.paused, isTrue);

      comeBack(tester);
      await tester.pump();
      expect(audio.paused, isFalse);
      expect(audio.ambience, isNull);
      expect(audio.orders, ['pause', 'resume']);
    });

    testWidgets('only out of focus, as under the notification shade, '
        'nothing is silenced', (tester) async {
      comeBackWhenDone(tester);
      await pumpApp(tester, saveStore: MemorySaveStore());
      final audio = audioOf(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(audio.orders, isEmpty);
    });
  });
}
