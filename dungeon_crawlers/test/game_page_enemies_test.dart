import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/enemies/enemy_brain.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;

/// A die that always shows [roll]: 0 makes every enemy drop its potion and
/// 0.99 makes none.
class _Loaded implements Random {
  _Loaded(this.roll);

  final double roll;

  @override
  double nextDouble() => roll;

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  /// Runs the game until [enemy] is in [state], for [frames] frames at most.
  Future<void> runUntil(
    WidgetTester tester,
    DungeonEnemy enemy,
    EnemyState state, {
    int frames = 120,
  }) async {
    for (var i = 0; i < frames && enemy.brain.state != state; i++) {
      await pumpFrames(tester);
    }
    expect(enemy.brain.state, state);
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

  /// Draws [enemy] as the game does, into a picture the size of its sprite
  /// box, and returns the pixels: four bytes each, red first.
  Future<ByteData> picture(WidgetTester tester, DungeonEnemy enemy) async {
    final recorder = ui.PictureRecorder();
    enemy.render(Canvas(recorder));
    final drawn = recorder.endRecording();
    final pixels = await tester.runAsync(() async {
      final image = await drawn.toImage(
        enemy.size.x.ceil(),
        enemy.size.y.ceil(),
      );
      return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    });
    return pixels!;
  }

  /// Moves the hero so that the middle of its body is on [point].
  void standOn(BonfireGame game, Vector2 point) {
    final hero = heroOf(game);
    hero.position += point - hero.rectCollision.center.toVector2();
  }

  group('at the start of a level', () {
    for (final levelIndex in [_nightVault, lastLevelIndex]) {
      testWidgets('level $levelIndex has its enemies, each on its tile, and '
          'none of them stirs while the hero stands in the starting room', (
        tester,
      ) async {
        final game = await pumpGamePage(tester, levelIndex: levelIndex);
        final hero = heroOf(game);
        final spawns = levelEnemySpawns[levelIndex];
        final enemies = game.query<DungeonEnemy>().toList();

        expect(enemies, hasLength(spawns.length));
        for (final spawn in spawns) {
          final centre = Vector2(spawn.centreX(24), spawn.centreY(24));
          final onTile = enemies.where(
            (e) =>
                e.type == spawn.type && e.bodyCentre.distanceTo(centre) < 0.01,
          );
          expect(
            onTile,
            hasLength(1),
            reason: '${spawn.type.name} on (${spawn.tileX}, ${spawn.tileY})',
          );
        }

        final places = [for (final e in enemies) e.position.clone()];
        var blowSeen = false;
        for (var i = 0; i < 150; i++) {
          await pumpFrames(tester);
          blowSeen =
              blowSeen ||
              game.world.children.whereType<DamageHitbox>().isNotEmpty;
        }

        expect([for (final e in enemies) e.position], places);
        expect(enemies.map((e) => e.brain.state).toSet(), {EnemyState.idle});
        expect(blowSeen, isFalse);
        expect(hero.life.value, hero.life.max);
        expect(find.text('100/100'), findsOneWidget);
      });
    }

    testWidgets('an enemy has the life of its type and a body that fits a '
        'one-tile gap', (tester) async {
      final game = await pumpGamePage(tester);

      for (final enemy in game.query<DungeonEnemy>()) {
        expect(enemy.life.value, enemy.type.maxLife);
        expect(enemy.life.max, enemy.type.maxLife);
        expect(enemy.rectCollision.width, lessThan(24));
        expect(enemy.rectCollision.height, lessThan(24));
        expect(enemy.rectCollision.width, greaterThan(10));
      }
    });
  });

  group('the hero\'s attack', () {
    testWidgets('takes the hero\'s attack damage off an enemy in front of it, '
        'and enough blows kill it', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final defeated = <EnemyType>[];
      // The hero starts facing right, so the enemy goes on its right.
      final enemy = await addEnemy(
        tester,
        game,
        offset: Vector2(34, 0),
        onDefeated: defeated.add,
      );
      expect(hero.attackDamage, 25);

      await strike(tester, game, enemy);
      expect(enemy.life.value, vaultSentry.maxLife - 25);
      expect(enemy.isDead, isFalse);
      expect(defeated, isEmpty);

      // Three blows of 25 against 60 life, each after the hero's cooldown.
      await runFrames(tester, 30);
      await strike(tester, game, enemy);
      expect(enemy.life.value, vaultSentry.maxLife - 50);

      await runFrames(tester, 30);
      await strike(tester, game, enemy);
      expect(enemy.life.value, 0);
      expect(enemy.isDead, isTrue);
      expect(enemy.brain.state, EnemyState.dead);
      expect(defeated, [vaultSentry]);

      // It fades, then it is gone, and it was reported only once.
      for (var i = 0; i < 60 && enemy.isMounted; i++) {
        await pumpFrames(tester);
      }
      expect(enemy.isMounted, isFalse);
      expect(game.query<DungeonEnemy>(), isNot(contains(enemy)));
      expect(defeated, [vaultSentry]);
    });

    testWidgets('does not reach an enemy behind the hero', (tester) async {
      final game = await pumpGamePage(tester);
      final enemy = await addEnemy(tester, game, offset: Vector2(-34, 0));

      heroOf(game).execAttack();
      await runFrames(tester, 40);

      expect(enemy.life.value, vaultSentry.maxLife);
    });

    testWidgets('wakes an enemy that had not noticed the hero, and it comes '
        'for the hero', (tester) async {
      final game = await pumpGamePage(tester);
      // On screen, further off than a Vault Sentry notices (132 px) but
      // nearer than it gives up (198 px): the corner the 'too far away'
      // test uses. Only the blow can be what sets it going.
      final enemy = await addEnemy(tester, game, offset: Vector2(-126, -126));
      await pumpFrames(tester, 5);
      expect(enemy.brain.state, EnemyState.idle);
      final before = distanceToHero(game, enemy);
      expect(before, greaterThan(vaultSentry.noticeRadius));

      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 5, 'test');
      expect(enemy.life.value, vaultSentry.maxLife - 5);
      await pumpFrames(tester, 45);

      expect(enemy.brain.state, EnemyState.chase);
      // The blow shoves it 10 px further off first; after that 45 frames at
      // 65 px a second bring it about 40 px nearer.
      expect(distanceToHero(game, enemy), lessThan(before - 15));
    });

    /// Puts an enemy to the right of the hero, within its reach, and lets it
    /// strike, so that it is standing still, recovering, when the hero hits
    /// it. An enemy that is winding up holds its ground whatever it weighs.
    Future<DungeonEnemy> recoveringEnemy(
      WidgetTester tester,
      BonfireGame game, {
      EnemyType type = bloodCrawler,
      double distance = 30,
    }) async {
      // A swing at nothing first, so the knight's sheet is decoded and the
      // real blow lands without delay.
      heroOf(game).execAttack();
      await runFrames(tester, 40);
      final enemy = await addEnemy(
        tester,
        game,
        type: type,
        offset: Vector2(distance, 0),
      );
      await runUntil(tester, enemy, EnemyState.recover);
      return enemy;
    }

    testWidgets('shoves a light enemy back, still facing the hero', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final enemy = await recoveringEnemy(tester, game);
      final before = distanceToHero(game, enemy);
      // It is on the hero's right, so it looks left: the sheets are drawn
      // facing right and mirrored for that.
      expect(enemy.hDirection, Direction.left);
      expect(enemy.animation?.isFlipHorizontally, isTrue);

      await strike(tester, game, enemy);
      // Bonfire turns a body to face the way it moves, and the shove moves
      // it away from the hero.
      for (var i = 0; i < 12; i++) {
        await pumpFrames(tester);
        expect(enemy.hDirection, Direction.left, reason: 'frame $i');
        expect(enemy.direction, Direction.left, reason: 'frame $i');
        expect(enemy.animation?.isFlipHorizontally, isTrue, reason: 'frame $i');
      }

      expect(enemy.brain.state, EnemyState.recover);
      expect(
        distanceToHero(game, enemy) - before,
        closeTo(bloodCrawler.knockback, 3),
      );
    });

    testWidgets('shows on the enemy: a flash and the damage as a number', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      Iterable<TextDamageComponent> numbers() {
        return game.world.children.whereType<TextDamageComponent>();
      }

      // Recovering, so that the only wash on it can be the flash: a wind-up
      // tints the enemy too.
      final enemy = await recoveringEnemy(tester, game);
      expect(enemy.paint.colorFilter, isNull);
      expect(numbers(), isEmpty);

      await strike(tester, game, enemy);
      await pumpFrames(tester);
      expect(enemy.paint.colorFilter, isNotNull);
      await pumpFrames(tester);
      expect(numbers(), hasLength(1));

      // The flash is 0.12 s, and the crawler rests for 0.7 s.
      await pumpFrames(tester, 10);
      expect(enemy.brain.state, EnemyState.recover);
      expect(enemy.paint.colorFilter, isNull);
    });

    testWidgets('cannot shove an enemy into a wall', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      // Up against the east wall of the starting room, which is the left
      // edge of tile column 52. The crawler has 7 px of room behind it and
      // is shoved 14.
      const wall = 52 * 24.0;
      standOn(game, Vector2(wall - 44, hero.rectCollision.center.dy));
      await pumpFrames(tester, 5);
      final enemy = await recoveringEnemy(tester, game);
      final before = enemy.rectCollision.right;
      expect(before, lessThan(wall));

      await strike(tester, game, enemy);
      var deepest = before;
      for (var i = 0; i < 12; i++) {
        await pumpFrames(tester);
        deepest = max(deepest, enemy.rectCollision.right);
      }

      // Bonfire lets a body into a wall for a frame before it puts it back.
      expect(deepest, lessThan(wall + 3));
      expect(enemy.rectCollision.right, greaterThan(before + 3));
      expect(enemy.rectCollision.right, lessThanOrEqualTo(wall + 0.01));
    });

    testWidgets('leaves an Orc Brute standing where it was', (tester) async {
      final game = await pumpGamePage(tester);
      // Recovering, as the light enemy above is when it is shoved. Hit
      // during its wind-up it would hold its ground whatever it weighed.
      final enemy = await recoveringEnemy(
        tester,
        game,
        type: orcBrute,
        distance: 36,
      );
      final place = enemy.position.clone();

      await strike(tester, game, enemy);
      await pumpFrames(tester, 12);

      expect(enemy.brain.state, EnemyState.recover);
      expect(enemy.life.value, orcBrute.maxLife - 25);
      expect(enemy.position, place);
    });
  });

  group('an enemy', () {
    testWidgets('that notices the hero closes the distance', (tester) async {
      final game = await pumpGamePage(tester);
      final enemy = await addEnemy(tester, game, offset: Vector2(-100, 0));
      final before = distanceToHero(game, enemy);

      await pumpFrames(tester, 40);

      expect(enemy.brain.state, EnemyState.chase);
      // 40 frames at 65 px a second is about 40 px.
      expect(distanceToHero(game, enemy), lessThan(before - 25));
      expect(heroOf(game).life.value, 100, reason: 'it is not in reach yet');
    });

    testWidgets('stops when it is within reach, without pushing the hero', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final heroPlace = hero.position.clone();
      final enemy = await addEnemy(tester, game, offset: Vector2(-70, 0));

      await runUntil(tester, enemy, EnemyState.windUp);
      final enemyPlace = enemy.position.clone();
      await pumpFrames(tester, 10);

      expect(distanceToHero(game, enemy), lessThanOrEqualTo(vaultSentry.reach));
      expect(distanceToHero(game, enemy), greaterThan(vaultSentry.reach - 3));
      expect(enemy.position, enemyPlace);
      expect(hero.position, heroPlace);
    });

    testWidgets('slides along a wall, across the seam between two of its '
        'tiles, and through a doorway to reach the hero', (tester) async {
      final game = await pumpGamePage(tester);
      // The hero waits up the corridor north of the starting room, which is
      // columns 46 and 47. The enemy starts under the room's top wall, to
      // the right of the doorway: a straight line to the hero presses it
      // into the wall as hard as it carries it along, which is how a body
      // jams where two wall tiles meet. It has to cross the seam between
      // columns 50 and 49, then get round the doorway's corner. (Going
      // left is what jams: coming from the other side Bonfire happens to
      // meet the two tiles in the harmless order.)
      standOn(game, Vector2(47 * 24, 64 * 24 + 12));
      await pumpFrames(tester, 30);
      final heroPlace = heroOf(game).position.clone();
      final enemy = await addEnemy(
        tester,
        game,
        type: bloodCrawler,
        offset: Vector2(94, 102),
      );
      expect(
        game.camera.visibleWorldRect.overlaps(enemy.rectCollision),
        isTrue,
      );
      expect(enemy.rectCollision.left, greaterThan(50 * 24));

      // About 140 px of walking at 80 px a second.
      await runUntil(tester, enemy, EnemyState.windUp, frames: 300);

      expect(
        distanceToHero(game, enemy),
        lessThanOrEqualTo(bloodCrawler.reach),
      );
      expect(heroOf(game).position, heroPlace);
    });

    testWidgets('in reach warns, then strikes for its damage, then rests', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(30, 0));

      await runUntil(tester, enemy, EnemyState.windUp, frames: 10);
      await pumpFrames(tester, 10);
      // The warning: a wash of colour, and a lean away from the hero.
      expect(enemy.paint.colorFilter, isNotNull);
      expect(enemy.lungeOffset.x, greaterThan(0));
      expect(hero.life.value, 100, reason: 'nothing lands during the wind-up');

      await runUntil(tester, enemy, EnemyState.strike);
      expect(hero.life.value, 100 - vaultSentry.damage);
      await pumpFrames(tester, 4);
      expect(
        enemy.lungeOffset.x,
        lessThan(-5),
        reason: 'it lunges at the hero',
      );
      expect(find.text('90/100'), findsOneWidget);

      await runUntil(tester, enemy, EnemyState.recover);
      await pumpFrames(tester, 30);
      expect(enemy.brain.state, EnemyState.recover);
      expect(enemy.lungeOffset, Vector2.zero());
      expect(enemy.paint.colorFilter, isNull);
      expect(
        hero.life.value,
        100 - vaultSentry.damage,
        reason: 'one blow only',
      );

      // Its blows are not melee hitboxes, which hit whatever they overlap.
      expect(game.world.children.whereType<DamageHitbox>(), isEmpty);
    });

    testWidgets('has its strike halved by a guard raised during the wind-up', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(30, 0));

      await runUntil(tester, enemy, EnemyState.windUp, frames: 10);
      await tester.tap(touchButton('Defend'));
      await runUntil(tester, enemy, EnemyState.strike);

      expect(hero.life.value, 100 - vaultSentry.damage / 2);
    });

    testWidgets('misses a hero who steps away during the wind-up', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(30, 0));

      await runUntil(tester, enemy, EnemyState.windUp, frames: 10);
      // Half a second of walking, which is what the wind-up allows.
      hero.onJoystickChangeDirectional(
        JoystickDirectionalEvent(
          directional: JoystickMoveDirectional.MOVE_LEFT,
        ),
      );
      await runUntil(tester, enemy, EnemyState.strike);
      hero.onJoystickChangeDirectional(
        JoystickDirectionalEvent(directional: JoystickMoveDirectional.IDLE),
      );

      expect(distanceToHero(game, enemy), greaterThan(vaultSentry.strikeReach));
      expect(hero.life.value, 100);
      // It lunged at where the hero was, and has to recover all the same.
      await runUntil(tester, enemy, EnemyState.recover);
    });

    testWidgets('carries a life bar over its head from the start, which '
        'empties as it is hurt and goes when it dies', (tester) async {
      final game = await pumpGamePage(tester);
      // Too far off to notice the hero, so it is drawn as it stands.
      final enemy = await addEnemy(tester, game, offset: Vector2(-126, -126));
      // The bar is 20 px wide and 3 px high, in the middle of the sprite
      // box and just above 35% of the way down it. These are a pixel near
      // its left end and one near its right end.
      final row = (enemy.size.y * 0.35 - 1.5).floor();
      final nearLeft = ((enemy.size.x - 20) / 2 + 3).floor();
      final nearRight = ((enemy.size.x + 20) / 2 - 4).floor();
      Future<bool> isFilled(int column) async {
        final pixels = await picture(tester, enemy);
        final at = (row * enemy.size.x.ceil() + column) * 4;
        final red = pixels.getUint8(at);
        final green = pixels.getUint8(at + 1);
        final alpha = pixels.getUint8(at + 3);
        return alpha > 200 && red > 200 && green < 100;
      }

      // Unhurt: the bar is there, and full. It is what tells a Vault Sentry
      // from the Soldier the player may be playing, drawn from the same
      // sheets at the same size.
      expect(await isFilled(nearLeft), isTrue);
      expect(await isFilled(nearRight), isTrue);

      enemy.life.handleAttack(
        AttackOriginEnum.PLAYER_OR_ALLY,
        vaultSentry.maxLife / 2,
        'test',
      );
      expect(await isFilled(nearLeft), isTrue);
      expect(await isFilled(nearRight), isFalse);

      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      expect(enemy.isDead, isTrue);
      expect(await isFilled(nearLeft), isFalse);
    });

    testWidgets('too far away to notice the hero stays put', (tester) async {
      final game = await pumpGamePage(tester);
      // The far corner of the starting room: on screen, but out of range.
      final enemy = await addEnemy(tester, game, offset: Vector2(-126, -126));
      final place = enemy.position.clone();
      expect(
        game.camera.visibleWorldRect.overlaps(enemy.rectCollision),
        isTrue,
      );
      expect(
        distanceToHero(game, enemy),
        greaterThan(vaultSentry.noticeRadius),
      );

      await pumpFrames(tester, 90);

      expect(enemy.brain.state, EnemyState.idle);
      expect(enemy.position, place);
    });

    testWidgets('off screen stays put, however close the hero is', (
      tester,
    ) async {
      // A wide, short screen, as a phone held sideways has: the hero sees
      // less far up and down than an enemy's notice radius.
      tester.view.physicalSize = const Size(640, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final edge = game.camera.visibleWorldRect.top;
      final enemy = await addEnemy(
        tester,
        game,
        type: bloodCrawler,
        offset: Vector2(0, edge - 12 - hero.rectCollision.center.dy),
      );
      final place = enemy.position.clone();
      expect(
        game.camera.visibleWorldRect.overlaps(enemy.rectCollision),
        isFalse,
      );
      expect(distanceToHero(game, enemy), lessThan(bloodCrawler.noticeRadius));

      await pumpFrames(tester, 90);
      expect(enemy.brain.state, EnemyState.idle);
      expect(enemy.position, place);

      // The same enemy, the same distance, but in view: it comes.
      enemy.position.y += 30;
      await pumpFrames(tester, 30);
      expect(enemy.brain.state, EnemyState.chase);
      expect(enemy.position.y, greaterThan(place.y + 40));
    });

    testWidgets('off screen but within the hero\'s blow, fights back', (
      tester,
    ) async {
      // A tall, narrow window with the camera zoom at its highest: the
      // screen shows 48 px either side of the hero, and the blow reaches
      // further than that. (On a wider screen it never does.)
      tester.view.physicalSize = const Size(340, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = GameSettingsController.instance;
      settings.update(settings.value.copyWith(cameraZoom: 1.5));
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      await placeHero(tester, game, hero.rectCollision.center.toVector2());

      final enemy = await addEnemy(tester, game, offset: Vector2(40, 0));
      // Just past the right of the screen.
      enemy.position.x +=
          game.camera.visibleWorldRect.right + 1 - enemy.rectCollision.left;
      expect(
        game.camera.visibleWorldRect.overlaps(enemy.rectCollision),
        isFalse,
      );
      final place = enemy.position.clone();

      await strike(tester, game, enemy);
      await pumpFrames(tester, 30);

      expect(enemy.brain.state, isNot(EnemyState.idle));
      expect(enemy.position, isNot(place));
    });

    testWidgets('gives up when the hero dies', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(tester, game, offset: Vector2(-80, 0));
      await runUntil(tester, enemy, EnemyState.chase, frames: 10);

      hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await pumpFrames(tester, 3);
      final place = enemy.position.clone();
      await pumpFrames(tester, 20);

      expect(enemy.brain.state, EnemyState.idle);
      expect(enemy.position, place);
    });

    testWidgets('that is dying is not in the hero\'s way', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final enemy = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(24, 0),
      );
      final start = hero.position.x;

      // A living enemy is in the way: the hero can only shoulder it along.
      hero.onJoystickChangeDirectional(
        JoystickDirectionalEvent(
          directional: JoystickMoveDirectional.MOVE_RIGHT,
        ),
      );
      await pumpFrames(tester, 12);
      final blocked = hero.position.x - start;
      expect(blocked, lessThan(15), reason: 'the hero walked through it');

      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      final corpse = enemy.position.clone();
      final from = hero.position.x;
      await pumpFrames(tester, 12);

      // 12 frames at 108 px a second.
      expect(hero.position.x - from, greaterThan(19));
      expect(enemy.position, corpse);
    });
  });

  group('a defeated enemy', () {
    testWidgets('tells the page once and leaves a potion the hero can pick '
        'up', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      // The page's own handlers, as it gave them to the level's enemies.
      final ofTheLevel = game.query<DungeonEnemy>().first;
      var reports = 0;
      final enemy = await addEnemy(
        tester,
        game,
        type: bloodCrawler,
        offset: Vector2(60, 0),
        onDefeated: (type) {
          reports++;
          ofTheLevel.onDefeated!(type);
        },
        onPickup: ofTheLevel.onPickup,
        random: _Loaded(0),
      );
      final onTheFloor = game.query<ItemPickup>().toSet();
      final whereItFell = enemy.bodyCentre;

      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      // A second blow in the same frame finds nothing to kill.
      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      for (var i = 0; i < 60 && enemy.isMounted; i++) {
        await pumpFrames(tester);
      }

      expect(reports, 1);
      expect(find.text('Blood Crawler defeated'), findsOneWidget);
      final dropped = game.query<ItemPickup>().toSet().difference(onTheFloor);
      expect(dropped, hasLength(1));
      expect(dropped.single.item, healthPotion);
      expect(
        dropped.single.rectCollision.center.toVector2().distanceTo(whereItFell),
        lessThan(1),
      );
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);

      standOn(game, whereItFell);
      for (var i = 0; i < 60 && dropped.single.isMounted; i++) {
        await pumpFrames(tester);
      }
      await pumpFrames(tester, 2);

      expect(dropped.single.isMounted, isFalse);
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
      expect(find.text('Picked up Health Potion'), findsOneWidget);
      expect(reports, 1);
      expect(hero.isDead, isFalse);
    });

    testWidgets('leaves nothing when the roll goes against it', (tester) async {
      final game = await pumpGamePage(tester);
      final enemy = await addEnemy(
        tester,
        game,
        type: orcBrute,
        offset: Vector2(60, 0),
        onPickup: (_) {},
        random: _Loaded(0.99),
      );
      final onTheFloor = game.query<ItemPickup>().length;

      enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      for (var i = 0; i < 60 && enemy.isMounted; i++) {
        await pumpFrames(tester);
      }

      expect(enemy.isMounted, isFalse);
      expect(game.query<ItemPickup>(), hasLength(onTheFloor));
    });

    testWidgets('reporting after the page is gone is ignored', (tester) async {
      final game = await pumpGamePage(tester);
      final enemy = game.query<DungeonEnemy>().first;

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();

      expect(() => enemy.onDefeated!(enemy.type), returnsNormally);
    });
  });

  group('the page', () {
    testWidgets('keeps the same game widget when the health bar changes', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final widget = tester.widget(find.byType(BonfireWidget));
      final enemies = game.query<DungeonEnemy>().toList();

      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 10, 'test');
      await pumpFrames(tester, 3);
      expect(find.text('90/100'), findsOneWidget);
      GameSettingsController.instance.update(
        GameSettingsController.instance.value.copyWith(brightness: 0.9),
      );
      await pumpFrames(tester, 3);

      expect(tester.widget(find.byType(BonfireWidget)), same(widget));
      expect(currentGame(tester), same(game));
      expect(game.query<DungeonEnemy>().toList(), enemies);
    });

    testWidgets('stops the game while YOU DIED is shown', (tester) async {
      final game = await pumpGamePage(tester);
      final enemy = await addEnemy(tester, game, offset: Vector2(-100, 0));
      expect(game.paused, isFalse);

      heroOf(game).onDeath!();
      await runFrames(tester, 20);

      expect(find.text('YOU DIED'), findsOneWidget);
      expect(game.paused, isTrue);
      final place = enemy.position.clone();
      await runFrames(tester, 20);
      expect(enemy.position, place);
    });

    testWidgets('puts every enemy back after TRY AGAIN', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final atStart = levelEnemySpawns[lastLevelIndex].length;
      expect(enemiesOf(game), hasLength(atStart));

      // Defeat two of them.
      for (final enemy in enemiesOf(game).take(2)) {
        enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      }
      await pumpFrames(tester, 40);
      expect(game.query<DungeonEnemy>(), hasLength(atStart - 2));

      hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await runFrames(tester, 12);
      for (
        var i = 0;
        i < 200 && find.text('YOU DIED').evaluate().isEmpty;
        i++
      ) {
        await pumpFrames(tester);
      }
      await tester.tap(find.text('TRY AGAIN'));
      final retry = await waitForNewGame(tester, after: game);

      expect(retry.paused, isFalse);
      expect(enemiesOf(retry), hasLength(atStart));
      for (final enemy in enemiesOf(retry)) {
        expect(enemy.life.value, enemy.type.maxLife);
        expect(enemy.brain.state, EnemyState.idle);
      }
      expect(find.text('100/100'), findsOneWidget);
    });

    testWidgets('gives the next level its own enemies', (tester) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      expect(
        game.query<DungeonEnemy>(),
        hasLength(levelEnemySpawns[_nightVault].length),
      );

      game.query<LevelExit>().first.onExit();
      final next = await waitForNewGame(tester, after: game);

      expect(find.text('The Molten Depths'), findsOneWidget);
      expect(
        next.query<DungeonEnemy>(),
        hasLength(levelEnemySpawns[lastLevelIndex].length),
      );
    });
  });
}
