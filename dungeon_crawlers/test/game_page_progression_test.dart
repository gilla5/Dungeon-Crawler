import 'dart:ui' as ui;

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/hud/boss_health_bar.dart';
import 'package:dungeon_crawlers/hud/fps_counter.dart';
import 'package:dungeon_crawlers/hud/xp_bar.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;

const _openMessage = 'Forge Warden defeated. The exit is open.';

/// A hero with no death animation: YOU DIED is up the moment it falls, as
/// it is for every hero but the knight.
final _soldier = playableCharacters[1];

/// A count written the way the health panel writes life: '90/100'.
final _lifeLike = RegExp(r'^\d+/\d+$');

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  /// Kills [enemy] outright, as a blow from the hero would.
  void kill(SimpleEnemy enemy) {
    enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
  }

  /// Has the hero strike and runs the game until the blow has landed on
  /// [enemy]. The knight's swing has to be decoded the first time.
  Future<void> strike(
    WidgetTester tester,
    BonfireGame game,
    DungeonEnemy enemy,
  ) async {
    final before = enemy.life.value;
    heroOf(game).execAttack();
    for (var i = 0; i < 60 && enemy.life.value == before; i++) {
      await runFrames(tester, 1);
    }
    expect(enemy.life.value, lessThan(before), reason: 'the blow missed');
  }

  /// Puts an enemy of [type] on the hero's right, where a hero faces at
  /// the start, reporting to the page as the level's own enemies do.
  Future<DungeonEnemy> addEnemyOfThePage(
    WidgetTester tester,
    BonfireGame game,
    EnemyType type,
  ) {
    return addEnemy(
      tester,
      game,
      type: type,
      offset: Vector2(34, 0),
      onDefeated: game.query<DungeonEnemy>().first.onDefeated,
    );
  }

  /// One of the level's own enemies of [type] that is still alive.
  DungeonEnemy oneOf(BonfireGame game, EnemyType type) {
    return enemiesOf(game).firstWhere((enemy) => enemy.type == type);
  }

  /// Kills the hero and takes TRY AGAIN.
  Future<BonfireGame> dieAndRetry(
    WidgetTester tester,
    BonfireGame game, {
    int levelIndex = lastLevelIndex,
  }) async {
    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 12);
    for (var i = 0; i < 200 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await pumpFrames(tester);
    }
    await tester.tap(find.text('TRY AGAIN'));
    return waitForNewGame(tester, after: game, levelIndex: levelIndex);
  }

  /// Stands the hero in the forge room near enough for the boss to notice,
  /// and runs the game until the fight is on.
  Future<DungeonBoss> startFight(
    WidgetTester tester,
    BonfireGame game, {
    double away = 110,
  }) async {
    final boss = bossOf(game);
    await placeHero(
      tester,
      game,
      Vector2(forgeWarden.spawnX - away, forgeWarden.spawnY - 16),
    );
    for (var i = 0; i < 30 && !boss.brain.hasEngaged; i++) {
      await pumpFrames(tester);
    }
    expect(boss.brain.hasEngaged, isTrue, reason: 'the boss did not notice');
    return boss;
  }

  /// Draws [hero] as the game does, into a picture the size of its sprite
  /// box, and returns the lowest row of it that anything was drawn on.
  Future<int> lowestRowDrawn(WidgetTester tester, HeroPlayer hero) async {
    final recorder = ui.PictureRecorder();
    hero.render(Canvas(recorder));
    final drawn = recorder.endRecording();
    final width = hero.size.x.ceil();
    final height = hero.size.y.ceil();
    final pixels = await tester.runAsync(() async {
      final image = await drawn.toImage(width, height);
      return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    });
    for (var y = height - 1; y >= 0; y--) {
      for (var x = 0; x < width; x++) {
        if (pixels!.getUint8((y * width + x) * 4 + 3) > 0) return y;
      }
    }
    return -1;
  }

  /// Every text on screen that is written the way life is.
  List<String?> lifeLikeTexts(WidgetTester tester) {
    return [
      for (final text in tester.widgetList<Text>(find.byType(Text)))
        if (text.data != null && _lifeLike.hasMatch(text.data!)) text.data,
    ];
  }

  group('a new run', () {
    for (final levelIndex in [_nightVault, lastLevelIndex]) {
      testWidgets('started in level $levelIndex is at level 1 with no '
          'experience, and the hero is what it was before there were '
          'levels', (tester) async {
        final game = await pumpGamePage(tester, levelIndex: levelIndex);
        final hero = heroOf(game);

        expect(progressOf(tester).snapshot(), const ProgressSnapshot());
        expect(hero.life.value, 100);
        expect(hero.life.max, 100);
        expect(hero.attackDamage, 25);
        expect(hero.isShowingLevelUp, isFalse);
        expect(find.text('LV 1'), findsOneWidget);
        expect(xpBarFill(tester), 0);
        expect(find.text('100/100'), findsOneWidget);
      });
    }

    testWidgets('given progress to start from puts the hero at that level, '
        'whole', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(level: 3, xp: 30),
      );
      final hero = heroOf(game);

      expect(
        progressOf(tester).snapshot(),
        const ProgressSnapshot(level: 3, xp: 30),
      );
      expect(hero.life.value, 120);
      expect(hero.life.max, 120);
      expect(hero.attackDamage, 29);
      expect(find.text('LV 3'), findsOneWidget);
      expect(xpBarFill(tester), closeTo(30 / 150, 1e-9));
      expect(find.text('120/120'), findsOneWidget);
    });

    testWidgets('given progress that makes no sense starts from the nearest '
        'that does', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(level: 99, xp: -4),
      );

      expect(progressOf(tester).snapshot(), const ProgressSnapshot(level: 8));
      expect(heroOf(game).life.max, 170);
      expect(find.text('LV 8'), findsOneWidget);
      expect(xpBarFill(tester), 1);
    });
  });

  group('a kill', () {
    testWidgets('by the hero\'s own blows is worth the enemy\'s experience, '
        'and the HUD shows it without the game being built again', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final widget = tester.widget(find.byType(BonfireWidget));
      final crawler = await addEnemyOfThePage(tester, game, bloodCrawler);

      // Two blows of 25 against 40 life.
      await strike(tester, game, crawler);
      expect(crawler.isDead, isFalse);
      expect(progressOf(tester).xp, 0);
      await runFrames(tester, 30);
      await strike(tester, game, crawler);
      expect(crawler.isDead, isTrue);
      await pumpFrames(tester, 2);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot(xp: 10));
      expect(xpBarFill(tester), closeTo(10 / 50, 1e-9));
      expect(find.text('LV 1'), findsOneWidget);
      expect(find.text('Blood Crawler defeated'), findsOneWidget);
      expect(tester.widget(find.byType(BonfireWidget)), same(widget));
      expect(currentGame(tester), same(game));
    });

    testWidgets('is worth what each kind of enemy is worth', (tester) async {
      final game = await pumpGamePage(tester);
      final progress = progressOf(tester);

      kill(oneOf(game, bloodCrawler));
      expect(progress.xp, 10);
      kill(oneOf(game, vaultSentry));
      expect(progress.xp, 28);
      await pumpFrames(tester, 2);
      expect(xpBarFill(tester), closeTo(28 / 50, 1e-9));

      // 63 in all: a level, and 13 towards the next.
      kill(oneOf(game, orcBrute));
      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 13));
    });

    testWidgets('is counted once, however many blows land on the body', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final progress = progressOf(tester);
      final sentry = oneOf(game, vaultSentry);

      kill(sentry);
      // A second blow in the same frame finds nothing to kill.
      kill(sentry);
      expect(progress.xp, 18);

      // Nor does one on the body as it fades.
      await pumpFrames(tester, 5);
      expect(sentry.isMounted, isTrue);
      kill(sentry);
      for (var i = 0; i < 60 && sentry.isMounted; i++) {
        await pumpFrames(tester);
      }
      expect(sentry.isMounted, isFalse);

      expect(progress.snapshot(), const ProgressSnapshot(xp: 18));
    });

    testWidgets('never writes experience the way life is written', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);

      kill(oneOf(game, bloodCrawler));
      await pumpFrames(tester, 2);
      expect(progressOf(tester).xp, 10);
      expect(lifeLikeTexts(tester), ['100/100']);

      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);
      expect(find.byType(InventoryPanel), findsOneWidget);
      expect(lifeLikeTexts(tester), ['100/100']);
    });
  });

  group('a level-up', () {
    testWidgets('from the hero\'s own blows raises the most life and the '
        'life it has by 10, says so, glows, and makes the next blow land '
        'harder', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);
      hero.life.handleAttack(AttackOriginEnum.WORLD, 30, 'test');
      expect(hero.life.value, 70);
      expect(hero.attackDamage, 25);
      // The crawler may strike before it dies: whatever that costs is
      // counted, so that the level's own share can be told apart.
      var taken = 0.0;
      hero.life.onRemoveLifeListener((removed) => taken += removed);
      final crawler = await addEnemyOfThePage(tester, game, bloodCrawler);

      await strike(tester, game, crawler);
      await runFrames(tester, 30);
      expect(hero.life.max, 100);
      expect(hero.isShowingLevelUp, isFalse);
      await strike(tester, game, crawler);
      expect(crawler.isDead, isTrue);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot(level: 2));
      expect(hero.life.max, 110);
      expect(hero.life.value, 70 - taken + 10);
      expect(hero.attackDamage, 27);
      expect(hero.isShowingLevelUp, isTrue);
      expect(hero.isDead, isFalse);

      await pumpFrames(tester, 2);
      expect(find.text('LV 2'), findsOneWidget);
      expect(find.text('LV 1'), findsNothing);
      expect(xpBarFill(tester), 0);
      expect(find.text('Level 2! Life and damage up'), findsOneWidget);
      expect(find.text('${hero.life.value.toInt()}/110'), findsOneWidget);

      // A sentry has 60 life: the blow that follows takes 27 of it.
      await runFrames(tester, 30);
      final sentry = await addEnemyOfThePage(tester, game, vaultSentry);
      await strike(tester, game, sentry);
      expect(sentry.life.value, vaultSentry.maxLife - 27);

      // The glow is short.
      await pumpFrames(tester, 60);
      expect(hero.isShowingLevelUp, isFalse);
    });

    testWidgets('leaves a wounded hero as wounded as it was: 10 more life, '
        'not all of it', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);
      hero.life.handleAttack(AttackOriginEnum.WORLD, 60, 'test');
      await pumpFrames(tester, 2);
      expect(find.text('40/100'), findsOneWidget);

      kill(oneOf(game, bloodCrawler));
      await pumpFrames(tester, 2);

      expect(hero.life.value, 50);
      expect(hero.life.max, 110);
      expect(find.text('50/110'), findsOneWidget);
      expect(lifeLikeTexts(tester), ['50/110']);
    });

    testWidgets('keeps a hero at full life at full life', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);

      kill(oneOf(game, bloodCrawler));
      await pumpFrames(tester, 2);

      expect(hero.life.value, 110);
      expect(hero.life.max, 110);
      expect(find.text('110/110'), findsOneWidget);
    });

    testWidgets('shows on the hero: a wash of gold, and a ring that spreads '
        'over the floor past its feet and is gone within a second', (
      tester,
    ) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);
      await pumpFrames(tester, 2);
      expect(hero.paint.colorFilter, isNull);
      final feet = await lowestRowDrawn(tester, hero);
      expect(feet, greaterThan(0), reason: 'the hero was not drawn');

      kill(oneOf(game, bloodCrawler));
      expect(hero.isShowingLevelUp, isTrue);
      // Half way through the glow.
      await pumpFrames(tester, 28);

      expect(hero.isShowingLevelUp, isTrue);
      expect(hero.paint.colorFilter, isNotNull);
      final ring = await lowestRowDrawn(tester, hero);
      expect(ring, greaterThan(feet + 5));

      await pumpFrames(tester, 32);
      expect(hero.isShowingLevelUp, isFalse);
      expect(hero.paint.colorFilter, isNull);
      expect(await lowestRowDrawn(tester, hero), lessThan(ring - 5));
    });

    testWidgets('adds to what the equipped weapon adds, and the inventory '
        'panel shows the level, the experience, the life and the damage', (
      tester,
    ) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);
      hero.weaponDamageBonus = 10;
      expect(hero.attackDamage, 35);

      // 18 for the sentry: level 2, and 8 towards level 3.
      kill(oneOf(game, vaultSentry));
      expect(hero.attackDamage, 37);
      hero.life.handleAttack(AttackOriginEnum.WORLD, 25, 'test');
      await pumpFrames(tester, 2);

      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);

      expect(find.byType(InventoryPanel), findsOneWidget);
      expect(find.text('HERO'), findsOneWidget);
      expect(find.text('Level 2'), findsOneWidget);
      expect(find.text('XP: 8 of 100 to level 3'), findsOneWidget);
      expect(find.text('Attack damage: 37'), findsOneWidget);
      expect(find.text('Health: 85/110'), findsOneWidget);
    });

    testWidgets('does not disturb a guard: a hit taken behind one still '
        'costs half', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(xp: 40),
      );
      final hero = heroOf(game);
      kill(oneOf(game, bloodCrawler));
      expect(hero.life.value, 110);

      // Not awaited: the guard is up at once, and the knight's guard
      // animation would wait on a decode that needs real time.
      hero.execDefend();
      hero.life.handleAttack(AttackOriginEnum.ENEMY, 20, 'test');

      expect(hero.life.value, 100);
      expect(hero.life.max, 110);
    });

    testWidgets('does nothing for a hero that is already dead', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      expect(hero.isDead, isTrue);

      hero.levelUp(maxLife: 110, damageBonus: 2);

      expect(hero.isDead, isTrue);
      expect(hero.life.value, 0);
      expect(hero.life.max, 100);
      expect(hero.attackDamage, 25);
      expect(hero.isShowingLevelUp, isFalse);
    });
  });

  group('the boss', () {
    testWidgets('is worth 150 when it dies, once: two levels for a new '
        'hero, and the message says so after the one about the exit', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final progress = progressOf(tester);
      final boss = await startFight(tester, game);
      hero.life.handleAttack(AttackOriginEnum.WORLD, 45, 'test');
      final before = hero.life.value;

      // Blows that do not kill are worth nothing.
      boss.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 100, 'test');
      expect(progress.snapshot(), const ProgressSnapshot());

      kill(boss);
      // A second blow in the same frame finds nothing to kill.
      kill(boss);

      expect(boss.isDead, isTrue);
      expect(progress.snapshot(), const ProgressSnapshot(level: 3));
      expect(hero.life.max, 120);
      expect(hero.life.value, before + 20);
      expect(hero.attackDamage, 29);
      expect(hero.isShowingLevelUp, isTrue);

      await pumpFrames(tester, 3);
      expect(find.text('LV 3'), findsOneWidget);
      expect(find.text(_openMessage), findsOneWidget);
      expect(find.text('Level 3! Life and damage up'), findsNothing);

      // The message about the exit has its two seconds, then this one.
      await pumpFrames(tester, 130);
      expect(find.text(_openMessage), findsNothing);
      expect(find.text('Level 3! Life and damage up'), findsOneWidget);

      await pumpFrames(tester, 130);
      expect(find.text('Level 3! Life and damage up'), findsNothing);
      expect(progress.snapshot(), const ProgressSnapshot(level: 3));
    });

    testWidgets('gives each Blood Crawler it called in the worth of any '
        'other', (tester) async {
      final game = await pumpGamePage(tester);
      final progress = progressOf(tester);
      final boss = await startFight(tester, game);
      final others = game.query<DungeonEnemy>().toSet();
      boss.life.handleAttack(
        AttackOriginEnum.PLAYER_OR_ALLY,
        forgeWarden.maxLife / 2,
        'test',
      );
      Set<DungeonEnemy> summoned() {
        return game.query<DungeonEnemy>().toSet().difference(others);
      }

      for (var i = 0; i < 200 && summoned().length < 2; i++) {
        await runFrames(tester, 1);
      }
      expect(summoned(), hasLength(2));
      expect(progress.xp, 0);

      final crawlers = summoned().toList();
      kill(crawlers.first);
      kill(crawlers.first);
      expect(progress.snapshot(), const ProgressSnapshot(xp: 10));
      kill(crawlers.last);
      expect(progress.snapshot(), const ProgressSnapshot(xp: 20));
      await pumpFrames(tester, 2);
      expect(xpBarFill(tester), closeTo(20 / 50, 1e-9));
    });

    testWidgets('has its level told even when the potion it leaves is '
        'picked up at once: the potion first, then the level', (tester) async {
      final game = await pumpGamePage(tester);
      final onTheFloor = game.query<ItemPickup>().toSet();

      kill(bossOf(game));
      await pumpFrames(tester, 3);
      expect(find.text(_openMessage), findsOneWidget);
      final dropped = game.query<ItemPickup>().toSet().difference(onTheFloor);
      expect(dropped, hasLength(1));

      // Straight onto it, well inside the two seconds of the first message.
      await placeHero(
        tester,
        game,
        dropped.single.rectCollision.center.toVector2(),
      );
      for (var i = 0; i < 40 && dropped.single.isMounted; i++) {
        await pumpFrames(tester);
      }
      await pumpFrames(tester, 2);
      expect(find.text('Picked up Health Potion'), findsOneWidget);
      expect(find.text(_openMessage), findsNothing);
      expect(find.text('Level 3! Life and damage up'), findsNothing);

      // The pickup has its two seconds, and the level is told after it.
      await pumpFrames(tester, 130);
      expect(find.text('Picked up Health Potion'), findsNothing);
      expect(find.text('Level 3! Life and damage up'), findsOneWidget);

      await pumpFrames(tester, 130);
      expect(find.text('Level 3! Life and damage up'), findsNothing);
    });

    testWidgets('has its level told after a kill made meanwhile that gains '
        'no level', (tester) async {
      final game = await pumpGamePage(tester);

      kill(bossOf(game));
      await pumpFrames(tester, 3);
      kill(oneOf(game, bloodCrawler));
      await pumpFrames(tester, 3);
      expect(
        progressOf(tester).snapshot(),
        const ProgressSnapshot(level: 3, xp: 10),
      );
      expect(find.text('Blood Crawler defeated'), findsOneWidget);
      expect(find.text(_openMessage), findsNothing);

      await pumpFrames(tester, 130);
      expect(find.text('Blood Crawler defeated'), findsNothing);
      expect(find.text('Level 3! Life and damage up'), findsOneWidget);

      await pumpFrames(tester, 130);
      expect(find.text('Level 3! Life and damage up'), findsNothing);
    });

    testWidgets('does not have its level told after a kill made meanwhile '
        'has gained a newer one', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(level: 2, xp: 80),
      );

      // 150: the 20 that level 3 still wanted, and 130 of its 150.
      kill(bossOf(game));
      await pumpFrames(tester, 3);
      expect(
        progressOf(tester).snapshot(),
        const ProgressSnapshot(level: 3, xp: 130),
      );
      expect(find.text(_openMessage), findsOneWidget);
      // 35 more: level 4, while 'Level 3!' is still waiting its turn.
      kill(oneOf(game, orcBrute));
      await pumpFrames(tester, 3);
      expect(
        progressOf(tester).snapshot(),
        const ProgressSnapshot(level: 4, xp: 15),
      );
      expect(find.text('Level 4! Life and damage up'), findsOneWidget);

      // Nothing comes after it to say the hero is level 3.
      for (var i = 0; i < 260; i++) {
        await pumpFrames(tester);
        expect(find.text('Level 3! Life and damage up'), findsNothing);
      }
      expect(find.text('Level 4! Life and damage up'), findsNothing);
      expect(find.text('LV 4'), findsOneWidget);
    });
  });

  group('a run that is over', () {
    testWidgets('earns nothing once the hero has fallen, before YOU DIED '
        'or behind it', (tester) async {
      final game = await pumpGamePage(tester);
      final progress = progressOf(tester);
      final hero = heroOf(game);
      final boss = bossOf(game);

      hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      // The hero is down, and the page is not told until it has finished
      // falling.
      expect(hero.isDead, isTrue);
      expect(find.text('YOU DIED'), findsNothing);
      kill(oneOf(game, orcBrute));
      kill(oneOf(game, orcBrute));
      expect(progress.snapshot(), const ProgressSnapshot());

      await runFrames(tester, 12);
      for (
        var i = 0;
        i < 200 && find.text('YOU DIED').evaluate().isEmpty;
        i++
      ) {
        await pumpFrames(tester);
      }
      expect(find.text('YOU DIED'), findsOneWidget);
      kill(oneOf(game, vaultSentry));
      kill(boss);
      await pumpFrames(tester, 2);

      expect(progress.snapshot(), const ProgressSnapshot());
      expect(hero.life.max, 100);
      expect(hero.life.value, 0);
      expect(find.text('LV 1'), findsOneWidget);
      expect(find.text('0/100'), findsOneWidget);
    });

    testWidgets('earns nothing after the win', (tester) async {
      final game = await pumpGamePage(tester);
      final progress = progressOf(tester);
      kill(oneOf(game, bloodCrawler));
      expect(progress.xp, 10);

      game.query<LevelExit>().first.onExit();
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);

      kill(oneOf(game, orcBrute));
      kill(bossOf(game));
      await pumpFrames(tester, 2);

      expect(progress.snapshot(), const ProgressSnapshot(xp: 10));
      expect(heroOf(game).life.max, 100);
    });

    testWidgets('is not told afterwards of a level gained just before the '
        'end', (tester) async {
      expect(_soldier.deathAsset, isNull);
      final game = await pumpGamePage(tester, character: _soldier);

      kill(bossOf(game));
      await pumpFrames(tester, 2);
      expect(progressOf(tester).level, 3);
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await runFrames(tester, 12);
      // Dead inside the first message's two seconds, with the level's line
      // still waiting behind it.
      expect(find.text('YOU DIED'), findsOneWidget);
      expect(find.text(_openMessage), findsOneWidget);

      for (var i = 0; i < 260; i++) {
        await pumpFrames(tester);
        expect(find.textContaining('Life and damage up'), findsNothing);
      }
      expect(find.text(_openMessage), findsNothing);
      expect(find.text('YOU DIED'), findsOneWidget);
    });
  });

  group('TRY AGAIN', () {
    testWidgets('puts the level, the experience, the life and the damage '
        'back to what they were when the level began', (tester) async {
      final game = await pumpGamePage(
        tester,
        startingProgress: const ProgressSnapshot(level: 2, xp: 30),
      );
      final progress = progressOf(tester);
      expect(heroOf(game).life.max, 110);
      expect(heroOf(game).attackDamage, 27);

      // 70 for the two brutes: level 3 exactly. Then 18 more.
      kill(oneOf(game, orcBrute));
      kill(oneOf(game, orcBrute));
      kill(oneOf(game, vaultSentry));
      await pumpFrames(tester, 2);
      expect(progress.snapshot(), const ProgressSnapshot(level: 3, xp: 18));
      expect(heroOf(game).life.max, 120);
      expect(heroOf(game).attackDamage, 29);
      expect(find.text('LV 3'), findsOneWidget);

      final retry = await dieAndRetry(tester, game);

      final hero = heroOf(retry);
      expect(progressOf(tester), same(progress));
      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 30));
      expect(hero.life.value, 110);
      expect(hero.life.max, 110);
      expect(hero.attackDamage, 27);
      expect(hero.isShowingLevelUp, isFalse);
      expect(find.text('LV 2'), findsOneWidget);
      expect(xpBarFill(tester), closeTo(30 / 100, 1e-9));
      expect(find.text('110/110'), findsOneWidget);

      // The same kills are worth the same again, and no more: dying is not
      // a way to earn them twice.
      kill(oneOf(retry, orcBrute));
      kill(oneOf(retry, orcBrute));
      expect(progress.snapshot(), const ProgressSnapshot(level: 3));
    });

    testWidgets('in a new run goes back to level 1, however far the '
        'attempt got', (tester) async {
      final game = await pumpGamePage(tester);
      kill(bossOf(game));
      await pumpFrames(tester, 2);
      expect(progressOf(tester).level, 3);
      expect(heroOf(game).life.max, 120);

      final retry = await dieAndRetry(tester, game);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot());
      expect(heroOf(retry).life.value, 100);
      expect(heroOf(retry).life.max, 100);
      expect(heroOf(retry).attackDamage, 25);
      expect(find.text('LV 1'), findsOneWidget);
      expect(find.text('100/100'), findsOneWidget);
    });

    testWidgets('leaves the game that was replaced unable to earn the new '
        'one anything', (tester) async {
      final game = await pumpGamePage(tester);
      final old = game.query<DungeonEnemy>().first;
      final oldBoss = bossOf(game);

      final retry = await dieAndRetry(tester, game);
      old.onDefeated!(orcBrute);
      old.onDefeated!(orcBrute);
      oldBoss.onMinionDefeated!(bloodCrawler);
      oldBoss.onDefeated!(forgeWarden);
      await pumpFrames(tester, 3);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot());
      expect(heroOf(retry).life.max, 100);
      expect(find.text('Orc Brute defeated'), findsNothing);
      expect(find.text('Level 2! Life and damage up'), findsNothing);
    });

    testWidgets('says nothing the failed attempt was saying or was about '
        'to say: not the open exit, and not a level that has been taken '
        'back', (tester) async {
      expect(_soldier.deathAsset, isNull);
      final game = await pumpGamePage(tester, character: _soldier);

      kill(bossOf(game));
      await pumpFrames(tester, 2);
      expect(progressOf(tester).level, 3);
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await runFrames(tester, 12);
      // Dead inside the first message's two seconds, with the level's line
      // still waiting behind it.
      expect(find.text(_openMessage), findsOneWidget);
      await tester.tap(find.text('TRY AGAIN'));

      // Longer than both lines would have had, two seconds each: while the
      // level loads again, which needs real time, and on into the attempt.
      bool loaded() {
        final now = currentGame(tester);
        return !identical(now, game) && levelLoaded(now, lastLevelIndex);
      }

      for (var i = 0; i < 280; i++) {
        if (loaded()) {
          await pumpFrames(tester);
        } else {
          await runFrames(tester, 1);
        }
        expect(find.text(_openMessage), findsNothing);
        expect(find.textContaining('Life and damage up'), findsNothing);
      }
      final retry = await waitForNewGame(tester, after: game);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot());
      expect(heroOf(retry).life.max, 100);
      expect(find.text('LV 1'), findsOneWidget);
      expect(find.text('100/100'), findsOneWidget);
    });
  });

  group('the next level', () {
    testWidgets('starts with the level and experience the last one ended '
        'with, and a hero whole at its raised life; TRY AGAIN there goes '
        'back to that, not to the start of the run', (tester) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      final progress = progressOf(tester);

      // The Night Vault's two brutes are worth 70: level 2, 20 over.
      final brutes = enemiesOf(game)
          .where((enemy) => enemy.type == orcBrute)
          .toList();
      expect(brutes, hasLength(2));
      brutes.forEach(kill);
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 40, 'test');
      await pumpFrames(tester, 2);
      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 20));
      expect(find.text('70/110'), findsOneWidget);
      final leftBehind = oneOf(game, vaultSentry);

      game.query<LevelExit>().first.onExit();
      final next = await waitForNewGame(tester, after: game);

      expect(find.text('The Molten Depths'), findsOneWidget);
      expect(progressOf(tester), same(progress));
      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 20));
      expect(heroOf(next).life.value, 110);
      expect(heroOf(next).life.max, 110);
      expect(heroOf(next).attackDamage, 27);
      expect(find.text('LV 2'), findsOneWidget);
      expect(xpBarFill(tester), closeTo(20 / 100, 1e-9));
      expect(find.text('110/110'), findsOneWidget);

      // What was left behind is worth nothing here.
      leftBehind.onDefeated!(orcBrute);
      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 20));

      // 80 more is level 3: both of this level's brutes and a crawler. Then
      // a death.
      kill(oneOf(next, orcBrute));
      kill(oneOf(next, orcBrute));
      kill(oneOf(next, bloodCrawler));
      expect(progress.snapshot(), const ProgressSnapshot(level: 3));
      expect(heroOf(next).life.max, 120);

      final retry = await dieAndRetry(tester, next);

      expect(progress.snapshot(), const ProgressSnapshot(level: 2, xp: 20));
      expect(heroOf(retry).life.value, 110);
      expect(heroOf(retry).life.max, 110);
      expect(heroOf(retry).attackDamage, 27);
      expect(find.text('LV 2'), findsOneWidget);
      expect(find.text('110/110'), findsOneWidget);
    });
  });

  group('the level and the experience bar on the HUD', () {
    testWidgets('are in the health panel, the bar under the health bar and '
        'as wide', (tester) async {
      await pumpGamePage(tester);

      final panel = tester.getRect(
        find
            .ancestor(
              of: find.byIcon(Icons.favorite_rounded),
              matching: find.byType(Container),
            )
            .first,
      );
      final health = tester.getRect(
        find.byWidgetPredicate(
          (w) =>
              w is LinearProgressIndicator &&
              w.semanticsLabel == null &&
              w.value == 1,
        ),
      );
      final xp = tester.getRect(find.byType(XpBar));
      final label = tester.getRect(find.byType(LevelLabel));

      expect(panel.contains(xp.topLeft), isTrue);
      expect(panel.contains(xp.bottomRight), isTrue);
      expect(panel.contains(label.topLeft), isTrue);
      expect(panel.contains(label.bottomRight), isTrue);
      expect(xp.width, health.width);
      expect(xp.left, health.left);
      expect(xp.top, greaterThan(health.bottom));
      expect(xp.height, lessThan(health.height));
    });

    testWidgets('fit on a narrow screen beside the longest name there is, '
        'at the highest level', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final longest = playableCharacters.reduce(
        (a, b) => a.name.length >= b.name.length ? a : b,
      );

      await pumpGamePage(
        tester,
        character: longest,
        startingProgress: const ProgressSnapshot(level: HeroProgress.maxLevel),
      );

      final panel = tester.getRect(
        find
            .ancestor(
              of: find.byIcon(Icons.favorite_rounded),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(find.text(longest.name.toUpperCase()), findsOneWidget);
      expect(find.text('170/170'), findsOneWidget);
      expect(find.text('LV 8'), findsOneWidget);
      expect(panel.left, greaterThanOrEqualTo(0));
      expect(panel.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });

    // Narrower still: the narrowest phones, and a window on a desktop
    // dragged as thin as it goes. The panel gives way and does not
    // overflow; the life count is never what gives.
    for (final width in const [320.0, 300.0]) {
      testWidgets('fit a screen ${width.toInt()} wide beside the longest name '
          'there is, at the highest level', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final longest = playableCharacters.reduce(
          (a, b) => a.name.length >= b.name.length ? a : b,
        );

        await pumpGamePage(
          tester,
          character: longest,
          startingProgress: const ProgressSnapshot(
            level: HeroProgress.maxLevel,
          ),
        );

        final panel = tester.getRect(
          find
              .ancestor(
                of: find.byIcon(Icons.favorite_rounded),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(find.text('170/170'), findsOneWidget);
        expect(find.text('LV 8'), findsOneWidget);
        expect(panel.left, greaterThanOrEqualTo(0));
        expect(panel.right, lessThanOrEqualTo(width));
        expect(tester.takeException(), isNull);
      });
    }

    for (final screen in const [Size(360, 640), Size(640, 360)]) {
      // What the narrow screen can be held to is less: see where the panel
      // is compared with the FPS counter below.
      final covered = screen.width >= 640
          ? 'cover nothing else'
          : 'add no width to the panel, which covers nothing else but the '
                'FPS counter that the test font\'s wide name already reached';
      testWidgets('on a ${screen.width.toInt()}x${screen.height.toInt()} '
          'screen $covered, with the FPS counter, the touch controls and '
          'the boss bar on, and a level-up being announced', (tester) async {
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        settings.update(
          settings.value.copyWith(showFps: true, showVirtualJoystick: true),
        );
        final game = await pumpGamePage(
          tester,
          startingProgress: const ProgressSnapshot(xp: 40),
        );
        // Close by: these screens show less of the room than the test's
        // usual one.
        final boss = await startFight(tester, game, away: 70);
        // The bar at its tallest, with the mark of the second phase on it.
        boss.life.handleAttack(
          AttackOriginEnum.PLAYER_OR_ALLY,
          forgeWarden.maxLife * 0.6,
          'test',
        );
        await pumpFrames(tester, 3);
        expect(find.text('ENRAGED'), findsOneWidget);
        // And a level gained while it is up.
        kill(oneOf(game, bloodCrawler));
        await pumpFrames(tester, 3);
        const levelUp = 'Level 2! Life and damage up';
        expect(find.text(levelUp), findsOneWidget);
        expect(find.text('LV 2'), findsOneWidget);

        Rect boxAround(Finder inside) {
          return tester.getRect(
            find.ancestor(of: inside, matching: find.byType(Container)).first,
          );
        }

        final panel = boxAround(find.byIcon(Icons.favorite_rounded));
        final message = tester.getRect(find.text(levelUp));
        final xp = tester.getRect(find.byType(XpBar));
        final label = tester.getRect(find.byType(LevelLabel));
        final others = {
          'the quit button': tester.getRect(
            find.byTooltip('Quit to main menu'),
          ),
          'the settings button': tester.getRect(
            find.byTooltip('Game Settings'),
          ),
          'the inventory button': tester.getRect(find.byTooltip('Inventory')),
          'the level name': tester.getRect(find.text('The Molten Depths')),
          'the boss bar': boxAround(find.text('FORGE WARDEN')),
          'the attack button': tester.getRect(touchButton('Attack')),
          'the defend button': tester.getRect(touchButton('Defend')),
          'the hints pill': boxAround(
            find.byIcon(Icons.lightbulb_outline_rounded),
          ),
          // Bonfire's joystick: an 80 px circle 100 px in from the bottom
          // left corner, which takes touches up to 50 px outside itself.
          'the joystick': Rect.fromCircle(
            center: Offset(140, screen.height - 140),
            radius: 40,
          ).inflate(50),
        };

        final whole = Offset.zero & screen;
        expect(find.byType(BossHealthBar), findsOneWidget);
        expect(whole.contains(panel.topLeft), isTrue, reason: '$panel');
        expect(whole.contains(panel.bottomRight), isTrue, reason: '$panel');
        expect(panel.contains(xp.topLeft), isTrue, reason: '$xp in $panel');
        expect(panel.contains(xp.bottomRight), isTrue, reason: '$xp in $panel');
        expect(panel.contains(label.topLeft), isTrue, reason: '$label');
        expect(panel.contains(label.bottomRight), isTrue, reason: '$label');
        for (final other in others.entries) {
          expect(
            panel.overlaps(other.value),
            isFalse,
            reason: 'the panel at $panel covers ${other.key} at ${other.value}',
          );
        }
        // The FPS counter is level with the panel, on its right. The level
        // is under the life count and no wider, so the panel is as wide as
        // it was without it: 12 of padding and the border beyond the count.
        final life = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is Text && _lifeLike.hasMatch(w.data ?? ''),
          ),
        );
        final fps = tester.getRect(find.byType(FpsCounter));
        expect(label.right, life.right);
        expect(label.width, lessThan(life.width));
        expect(panel.right - life.right, closeTo(13, 0.01));
        // On the narrow screen the two are not compared. The test font's
        // glyphs are square, near twice as wide as the game's, and in it
        // the hero's name and life count reach under the counter by
        // themselves, as they did before there were levels.
        if (screen.width >= 640) {
          expect(
            panel.overlaps(fps),
            isFalse,
            reason: 'the panel at $panel covers the FPS counter at $fps',
          );
        }
        expect(fps.overlaps(others['the boss bar']!), isFalse);
        // The announcement is a line of its own under the panel, clear of
        // the boss bar and on the screen from end to end.
        expect(message.top, greaterThanOrEqualTo(panel.bottom));
        expect(whole.contains(message.topLeft), isTrue, reason: '$message');
        expect(whole.contains(message.bottomRight), isTrue, reason: '$message');
        expect(
          message.overlaps(others['the boss bar']!),
          isFalse,
          reason:
              'the message at $message covers the boss bar at '
              '${others['the boss bar']}',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('reporting a kill after the page is gone is ignored', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final enemy = game.query<DungeonEnemy>().first;
    final boss = bossOf(game);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();

    expect(() => enemy.onDefeated!(orcBrute), returnsNormally);
    expect(() => enemy.onDefeated!(orcBrute), returnsNormally);
    expect(() => boss.onMinionDefeated!(bloodCrawler), returnsNormally);
    expect(() => boss.onDefeated!(forgeWarden), returnsNormally);
  });

  testWidgets('a hero built for a level is as its numbers say, with no '
      'page', (tester) async {
    final hero = HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
      maxLife: 130,
      levelDamageBonus: 6,
      weaponDamageBonus: 10,
    );

    expect(hero.life.value, 130);
    expect(hero.life.max, 130);
    expect(hero.attackDamage, 41);
  });
}
