import 'dart:math';

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/effects/camera_shake.dart';
import 'package:dungeon_crawlers/effects/slam_effect.dart';
import 'package:dungeon_crawlers/enemies/boss_brain.dart';
import 'package:dungeon_crawlers/enemies/boss_status.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/hud/boss_health_bar.dart';
import 'package:dungeon_crawlers/hud/fps_counter.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;

const _boss = forgeWarden;

/// Where the Forge Warden starts: the middle of the forge room.
final _lair = Vector2(_boss.spawnX, _boss.spawnY);

/// The middle of the corridor that leads into the forge room, a tile and a
/// half below its doorway: tile row 18, between columns 31 and 32.
final _corridor = Vector2(768, 18 * 24 + 12);

/// The middle of the doorway itself, the gap in the room's bottom wall:
/// tile row 17.
final _doorway = Vector2(768, 17 * 24 + 12);

/// How far down its room the middle of the boss's body comes while the
/// hero is out in the doorway or the corridor.
final _holdBackLine = _boss.arena.bottom - _boss.arena.standOff;

const _lockedMessage = 'The exit is sealed. Defeat the Forge Warden.';
const _openMessage = 'Forge Warden defeated. The exit is open.';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  /// The boss's name as its bar shows it.
  final barName = find.text('FORGE WARDEN');

  /// How full the boss's bar is drawn, from 0 to 1.
  double barFill(WidgetTester tester) {
    final bar = tester.widget<LinearProgressIndicator>(
      find.descendant(
        of: find.byType(BossHealthBar),
        matching: find.byType(LinearProgressIndicator),
      ),
    );
    return bar.value!;
  }

  double distanceToBoss(BonfireGame game) {
    return (heroOf(game).rectCollision.center -
            bossOf(game).rectCollision.center)
        .distance;
  }

  /// Runs the game until the boss is in [state], for [frames] frames at most.
  Future<void> runUntil(
    WidgetTester tester,
    DungeonBoss boss,
    BossState state, {
    int frames = 600,
  }) async {
    for (var i = 0; i < frames && boss.brain.state != state; i++) {
      await pumpFrames(tester);
    }
    expect(boss.brain.state, state);
  }

  /// Has the hero strike and runs the game until the blow has landed on
  /// the boss. The knight's swing has to be decoded the first time.
  Future<void> strike(WidgetTester tester, BonfireGame game) async {
    final boss = bossOf(game);
    final before = boss.life.value;
    heroOf(game).execAttack();
    for (var i = 0; i < 60 && boss.life.value == before; i++) {
      await runFrames(tester, 1);
    }
    expect(boss.life.value, lessThan(before), reason: 'the blow missed');
  }

  /// What [boss] would tell the page about itself.
  BossStatus statusOf(DungeonBoss boss) {
    return BossStatus(
      name: boss.type.name,
      life: boss.life.value,
      maxLife: boss.life.max,
      enraged: boss.brain.isEnraged,
    );
  }

  /// Takes [damage] off the boss as a blow from the hero would.
  void wound(DungeonBoss boss, double damage) {
    boss.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, damage, 'test');
  }

  /// Kills the hero and takes TRY AGAIN.
  Future<BonfireGame> dieAndRetry(WidgetTester tester, BonfireGame game) async {
    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 12);
    for (var i = 0; i < 200 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await pumpFrames(tester);
    }
    await tester.tap(find.text('TRY AGAIN'));
    return waitForNewGame(tester, after: game);
  }

  /// Stands the hero in the forge room, [away] to the left of the boss and
  /// near enough for it to notice, and runs the game until the fight is on.
  ///
  /// The hero is 16 px higher up the room than the boss as well. Level
  /// with it, the hero would be standing in the flame of the vent on tile
  /// (29, 13), and the vents' damage would be mixed up with the boss's.
  Future<DungeonBoss> startFight(
    WidgetTester tester,
    BonfireGame game, {
    double away = 110,
  }) async {
    final boss = bossOf(game);
    await placeHero(tester, game, _lair - Vector2(away, 16));
    for (var i = 0; i < 30 && !boss.brain.hasEngaged; i++) {
      await pumpFrames(tester);
    }
    expect(boss.brain.hasEngaged, isTrue, reason: 'the boss did not notice');
    return boss;
  }

  void walk(BonfireGame game, JoystickMoveDirectional directional) {
    heroOf(game).onJoystickChangeDirectional(
      JoystickDirectionalEvent(directional: directional),
    );
  }

  /// Turns the hero to face up the map, towards the forge room from its
  /// corridor, with two frames of walking that way: under 4 px.
  Future<void> faceUp(WidgetTester tester, BonfireGame game) async {
    walk(game, JoystickMoveDirectional.MOVE_UP);
    await pumpFrames(tester, 2);
    walk(game, JoystickMoveDirectional.IDLE);
    await pumpFrames(tester);
    expect(heroOf(game).direction, Direction.up);
  }

  group('at the start of a level', () {
    testWidgets('The Molten Depths has one Forge Warden, in the middle of '
        'the forge room, at full life, and it does not stir while the hero '
        'is in the starting room', (tester) async {
      final game = await pumpGamePage(tester);
      final bosses = game.query<DungeonBoss>().toList();

      expect(bosses, hasLength(1));
      final boss = bosses.single;
      expect(boss.type, forgeWarden);
      expect(boss.bodyCentre.distanceTo(_lair), lessThan(0.01));
      // Tile row 12, on the seam between columns 31 and 32.
      expect(boss.bodyCentre, Vector2(768, 300));
      expect(boss.life.value, forgeWarden.maxLife);
      expect(boss.life.max, forgeWarden.maxLife);
      // It is not one of the level's ordinary enemies.
      expect(game.query<DungeonEnemy>().toList(), isNot(contains(boss)));

      final place = boss.position.clone();
      await pumpFrames(tester, 150);

      expect(boss.position, place);
      expect(boss.brain.state, BossState.idle);
      expect(boss.brain.hasEngaged, isFalse);
      expect(barName, findsNothing);
      expect(heroOf(game).life.value, 100);
      expect(game.query<LevelExit>().every((exit) => exit.locked), isTrue);
    });

    testWidgets('The Night Vault has one Vault Keeper, in front of the exit, '
        'at full life, and a locked exit, and the Keeper does not stir while '
        'the hero is in the starting room', (tester) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      final bosses = game.query<DungeonBoss>().toList();

      expect(bosses, hasLength(1));
      final boss = bosses.single;
      expect(boss.type, vaultKeeper);
      // Tile row 15, on the seam between columns 54 and 55.
      expect(boss.bodyCentre, Vector2(1320, 372));
      expect(boss.life.value, vaultKeeper.maxLife);
      expect(game.query<DungeonEnemy>().toList(), isNot(contains(boss)));

      final place = boss.position.clone();
      await pumpFrames(tester, 150);

      expect(boss.position, place);
      expect(boss.brain.hasEngaged, isFalse);
      expect(find.text('VAULT KEEPER'), findsNothing);
      expect(heroOf(game).life.value, 100);
      expect(game.query<LevelExit>(), isNotEmpty);
      expect(game.query<LevelExit>().every((exit) => exit.locked), isTrue);
    });

    testWidgets('the Vault Keeper holds the vault\'s exit shut and says so, '
        'and its death opens it onto The Molten Depths', (tester) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);
      final exit = game.query<LevelExit>().first;

      await placeHero(tester, game, exit.rectCollision.center.toVector2());
      await pumpFrames(tester, 30);
      expect(
        find.text('The exit is sealed. Defeat the Vault Keeper.'),
        findsOneWidget,
      );
      expect(find.text('The Night Vault'), findsOneWidget);

      // Off the exit, so that it is not taken the moment it opens: two
      // tiles down the niche, short of the Keeper.
      await placeHero(
        tester,
        game,
        exit.rectCollision.center.toVector2() + Vector2(0, 48),
      );
      wound(bossOf(game), 1000);
      await pumpFrames(tester, 2);
      expect(exit.locked, isFalse);
      expect(
        find.text('Vault Keeper defeated. The exit is open.'),
        findsOneWidget,
      );
      expect(find.text('The Night Vault'), findsOneWidget);

      await placeHero(tester, game, exit.rectCollision.center.toVector2());
      final next = await waitForNewGame(tester, after: game);
      expect(find.text('The Molten Depths'), findsOneWidget);
      expect(bossOf(next).type, forgeWarden);
    });

    testWidgets('the boss towers over the hero, with a body small enough '
        'for the two-tile gaps of its room and a larger box for blows', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final boss = bossOf(game);
      final hero = heroOf(game);

      expect(boss.size.y, greaterThan(hero.size.y * 2.5));
      expect(boss.rectCollision.width, forgeWarden.bodyWidth);
      expect(boss.rectCollision.height, forgeWarden.bodyHeight);
      expect(boss.rectCollision.width, lessThanOrEqualTo(32));

      final hurt = boss.rectAttackable();
      expect(hurt.center, boss.rectCollision.center);
      expect(hurt.width, forgeWarden.hurtWidth);
      expect(hurt.height, forgeWarden.hurtHeight);
      expect(hurt.width, greaterThan(boss.rectCollision.width));
    });

    testWidgets('coming from The Night Vault, the level has its boss and a '
        'locked exit', (tester) async {
      final game = await pumpGamePage(tester, levelIndex: _nightVault);

      game.query<LevelExit>().first.onExit();
      final next = await waitForNewGame(tester, after: game);

      expect(find.text('The Molten Depths'), findsOneWidget);
      expect(bossOf(next).life.value, forgeWarden.maxLife);
      expect(next.query<LevelExit>().every((exit) => exit.locked), isTrue);
      expect(barName, findsNothing);
    });
  });

  group('the locked exit', () {
    testWidgets('does not let a hero standing on it win while the boss '
        'lives, and says why', (tester) async {
      final game = await pumpGamePage(tester);
      final exit = game.query<LevelExit>().first;
      expect(exit.locked, isTrue);
      expect(find.text(_lockedMessage), findsNothing);

      await placeHero(tester, game, exit.rectCollision.center.toVector2());
      await pumpFrames(tester, 30);

      expect(find.text('VICTORY'), findsNothing);
      expect(game.paused, isFalse);
      expect(find.text(_lockedMessage), findsOneWidget);
      expect(bossOf(game).isDead, isFalse);
    });

    testWidgets('tells the player once every few seconds, not every frame', (
      tester,
    ) async {
      var notices = 0;
      var exits = 0;
      final game = await pumpGamePage(tester);
      final exit = LevelExit(
        position:
            heroOf(game).rectCollision.center.toVector2() - Vector2.all(12),
        onExit: () => exits++,
        isLocked: () => true,
        onLocked: () => notices++,
      );
      game.add(exit);

      // Two seconds standing on it.
      await pumpFrames(tester, 125);
      expect(notices, 1);

      // Past the interval, it says so again.
      await pumpFrames(
        tester,
        (LevelExit.lockedNoticeInterval * 62.5).ceil() - 125 + 15,
      );
      expect(notices, 2);
      expect(exits, 0);
    });

    testWidgets('opens when the boss dies, and stepping on it then wins', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game, away: 60);
      final exits = game.query<LevelExit>().toList();

      // The hero's own blows first: the boss is on its right, where a hero
      // faces at the start.
      await strike(tester, game);
      expect(boss.life.value, forgeWarden.maxLife - 25);
      await runFrames(tester, 30);
      await strike(tester, game);
      expect(boss.life.value, forgeWarden.maxLife - 50);
      expect(exits.every((exit) => exit.locked), isTrue);

      // And the rest of its life at once.
      wound(boss, 1000);
      await pumpFrames(tester, 2);

      expect(boss.isDead, isTrue);
      expect(exits.any((exit) => exit.locked), isFalse);
      expect(find.text(_openMessage), findsOneWidget);
      expect(find.text('VICTORY'), findsNothing);

      await placeHero(
        tester,
        game,
        exits.first.rectCollision.center.toVector2(),
      );
      await runFrames(tester, 30);

      expect(find.text('VICTORY'), findsOneWidget);
      expect(game.paused, isTrue);
    });
  });

  group('the boss bar', () {
    testWidgets('is absent before the fight, appears when the boss notices '
        'the hero, follows its life and goes when it dies', (tester) async {
      final game = await pumpGamePage(tester);
      final widget = tester.widget(find.byType(BonfireWidget));
      expect(barName, findsNothing);

      final boss = await startFight(tester, game);
      await pumpFrames(tester, 2);
      expect(barName, findsOneWidget);
      expect(barFill(tester), 1);
      expect(find.text('ENRAGED'), findsNothing);

      wound(boss, 120);
      await pumpFrames(tester, 2);
      expect(barFill(tester), closeTo(360 / 480, 0.001));

      wound(boss, 60);
      await pumpFrames(tester, 2);
      expect(barFill(tester), closeTo(300 / 480, 0.001));
      // The hero's panel is the only one that counts life out in numbers.
      expect(find.textContaining('/480'), findsNothing);
      // The bar moved without the game being built again.
      expect(tester.widget(find.byType(BonfireWidget)), same(widget));
      expect(currentGame(tester), same(game));

      wound(boss, 1000);
      await pumpFrames(tester, 2);
      expect(barName, findsNothing);
    });

    testWidgets('appears for a boss that is hit before it has noticed '
        'anyone', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = bossOf(game);
      expect(barName, findsNothing);

      wound(boss, 10);
      await pumpFrames(tester, 2);

      expect(barName, findsOneWidget);
      expect(barFill(tester), closeTo(470 / 480, 0.001));
    });

    testWidgets('takes no touches', (tester) async {
      final game = await pumpGamePage(tester);
      await startFight(tester, game);
      await pumpFrames(tester, 2);

      // The bar's own, not the one every page of a Navigator sits under.
      final own = tester.widget<IgnorePointer>(
        find
            .descendant(
              of: find.byType(BossHealthBar),
              matching: find.byType(IgnorePointer),
            )
            .first,
      );
      expect(own.ignoring, isTrue);
      // And what that comes to: a touch on the bar does not land on it.
      expect(barName, findsOneWidget);
      expect(barName.hitTestable(), findsNothing);
    });

    for (final screen in const [Size(360, 640), Size(640, 360)]) {
      testWidgets('on a ${screen.width.toInt()}x${screen.height.toInt()} '
          'screen overlaps nothing else, with the FPS counter and the touch '
          'controls on', (tester) async {
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        settings.update(
          settings.value.copyWith(showFps: true, showVirtualJoystick: true),
        );
        final game = await pumpGamePage(tester);
        // Close by: these screens show less of the room than the test's
        // usual one.
        final boss = await startFight(tester, game, away: 70);
        // A message under the health panel as well, and the bar at its
        // tallest, with the mark of the second phase on it.
        wound(boss, forgeWarden.maxLife * 0.6);
        await pumpFrames(tester, 3);
        expect(find.text('Forge Warden is enraged'), findsOneWidget);
        expect(find.text('ENRAGED'), findsOneWidget);

        Rect boxAround(Finder inside) {
          return tester.getRect(
            find.ancestor(of: inside, matching: find.byType(Container)).first,
          );
        }

        final bar = boxAround(barName);
        final others = {
          'the quit button': tester.getRect(
            find.byTooltip('Quit to main menu'),
          ),
          'the settings button': tester.getRect(
            find.byTooltip('Game Settings'),
          ),
          'the inventory button': tester.getRect(find.byTooltip('Inventory')),
          'the level name': tester.getRect(find.text('The Molten Depths')),
          'the health panel': boxAround(find.byIcon(Icons.favorite_rounded)),
          'the message': tester.getRect(find.text('Forge Warden is enraged')),
          'the FPS counter': tester.getRect(find.byType(FpsCounter)),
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
        expect(bar.width, greaterThanOrEqualTo(200));
        expect(whole.contains(bar.topLeft), isTrue, reason: '$bar');
        expect(whole.contains(bar.bottomRight), isTrue, reason: '$bar');
        for (final other in others.entries) {
          expect(
            bar.overlaps(other.value),
            isFalse,
            reason: 'the bar at $bar covers ${other.key} at ${other.value}',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the fight', () {
    testWidgets('a boss that notices the hero comes for it, slower than '
        'the hero walks', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game, away: 125);
      final before = distanceToBoss(game);

      await pumpFrames(tester, 40);

      expect(boss.brain.state, BossState.chase);
      // 40 frames at 62 px a second is about 40 px.
      expect(distanceToBoss(game), lessThan(before - 25));
      expect(distanceToBoss(game), greaterThan(before - 50));
      expect(heroOf(game).life.value, 100, reason: 'it is not in reach yet');
    });

    testWidgets('in reach it warns, strikes for its damage, and rests', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game, away: 40);

      await runUntil(tester, boss, BossState.windUp, frames: 10);
      await pumpFrames(tester, 10);
      // The warning: a wash of colour, and a lean away from the hero, who
      // is on its left.
      expect(boss.paint.colorFilter, isNotNull);
      expect(boss.lungeOffset.x, greaterThan(0));
      expect(hero.life.value, 100, reason: 'nothing lands during the wind-up');

      await runUntil(tester, boss, BossState.strike);
      expect(hero.life.value, 100 - forgeWarden.damage);
      expect(find.text('80/100'), findsOneWidget);

      await runUntil(tester, boss, BossState.recover);
      await pumpFrames(tester, 30);
      expect(boss.brain.state, BossState.recover);
      expect(hero.life.value, 100 - forgeWarden.damage, reason: 'one blow');
      // Its blows are not melee hitboxes, which hit whatever they overlap.
      expect(game.world.children.whereType<DamageHitbox>(), isEmpty);
    });

    testWidgets('a standing boss cannot be shouldered out of the way', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game, away: 40);
      await runUntil(tester, boss, BossState.windUp, frames: 10);
      final place = boss.position.clone();
      final gap = boss.rectCollision.left - hero.rectCollision.right;
      expect(gap, greaterThan(10));

      // Half a second of walking into it: 54 px, if nothing stopped it.
      walk(game, JoystickMoveDirectional.MOVE_RIGHT);
      await pumpFrames(tester, 30);
      walk(game, JoystickMoveDirectional.IDLE);

      expect(boss.position, place);
      // The hero is stopped at its body.
      expect(
        boss.rectCollision.left - hero.rectCollision.right,
        closeTo(0, 1.5),
      );
    });

    testWidgets('the hero\'s blow lands on the drawn body, beyond the small '
        'box the boss collides with', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      // A swing at nothing first, so the knight's sheet is decoded and the
      // real blow lands without delay.
      hero.execAttack();
      await runFrames(tester, 40);
      // A boss that is winding up stands where it is, through the strike
      // and the rest after it: nearly two seconds.
      final boss = await startFight(tester, game, away: 40);
      await runUntil(tester, boss, BossState.windUp, frames: 10);
      final place = boss.position.clone();

      // 66 px to its left, facing it. The blow reaches 49 px: short of the
      // collision box, which starts 52 px away, and onto the box for blows,
      // which starts 44 px away.
      await placeHero(tester, game, boss.bodyCentre - Vector2(66, 0));
      final reach = hero.rectCollision.center.dx + 49;
      expect(reach, lessThan(boss.rectCollision.left - 2));
      expect(reach, greaterThan(boss.rectAttackable().left + 2));

      await strike(tester, game);

      expect(boss.life.value, forgeWarden.maxLife - 25);
      expect(boss.position, place);
    });

    for (final (what, behind) in [
      // Tiles (25, 12) and (25, 13): x 600 to 624, y 288 to 336.
      ('a pillar', Vector2(600 - 13, 312)),
      // Tile (30, 9): x 720 to 744, y 216 to 240.
      ('a brazier', Vector2(732, 216 - 13)),
    ]) {
      testWidgets('a hero behind $what is not safe: the boss comes round '
          'it', (tester) async {
        final game = await pumpGamePage(tester);
        final boss = bossOf(game);
        // Right behind it, on the side away from the boss: walking
        // straight at the hero presses the boss flat against it, too far
        // off to strike, and there it would stay.
        await placeHero(tester, game, behind);
        wound(boss, 1);
        expect(
          game.camera.visibleWorldRect.overlaps(boss.rectCollision),
          isTrue,
        );

        // About 130 px of walking at 62 px a second, a slam on the way,
        // and the way round.
        await runUntil(tester, boss, BossState.windUp, frames: 900);

        expect(distanceToBoss(game), lessThanOrEqualTo(forgeWarden.reach));
        expect(
          heroOf(game).rectCollision.center.toVector2().distanceTo(behind),
          lessThan(0.5),
        );
      });
    }
  });

  group('the ground slam', () {
    /// Starts a fight and runs it until the boss begins to warn of a slam,
    /// which it does once the fight is a few seconds old. Its strikes in the
    /// meantime are part of the fight.
    Future<DungeonBoss> untilSlamWarning(
      WidgetTester tester,
      BonfireGame game,
    ) async {
      final boss = await startFight(tester, game, away: 50);
      await runUntil(tester, boss, BossState.slamWarning);
      return boss;
    }

    Iterable<SlamEffect> rings(BonfireGame game) {
      return game.world.children.whereType<SlamEffect>();
    }

    testWidgets('warns with a ring on the floor as wide as the slam, then '
        'hits a hero still inside it, shakes the camera and bursts', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await untilSlamWarning(tester, game);
      final place = boss.position.clone();
      await pumpFrames(tester, 3);

      final ring = rings(game).single;
      expect(ring.radius, forgeWarden.slamRadius);
      expect(ring.hasLanded, isFalse);
      expect(ring.absoluteCenter.distanceTo(boss.bodyCentre), lessThan(0.01));
      expect(boss.paint.colorFilter, isNotNull);

      // Most of the way through the warning nothing has happened yet.
      final before = hero.life.value;
      await pumpFrames(tester, 40);
      expect(boss.brain.state, BossState.slamWarning);
      expect(ring.progress, greaterThan(0.5));
      expect(hero.life.value, before);
      expect(boss.position, place, reason: 'it stands still to slam');
      expect(distanceToBoss(game), lessThan(forgeWarden.slamRadius));

      await runUntil(tester, boss, BossState.recover, frames: 40);

      expect(hero.life.value, before - forgeWarden.slamDamage);
      expect(ring.hasLanded, isTrue);
      await pumpFrames(tester, 2);
      expect(
        game.camera.viewfinder.children.whereType<CameraShake>(),
        isNotEmpty,
      );
      // The burst fades and takes the ring with it; the shake ends.
      await pumpFrames(tester, 40);
      expect(rings(game), isEmpty);
      expect(game.camera.viewfinder.children.whereType<CameraShake>(), isEmpty);
      expect(hero.life.value, before - forgeWarden.slamDamage, reason: 'once');
    });

    testWidgets('misses a hero who has walked out of the ring by the time '
        'it lands', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await untilSlamWarning(tester, game);
      final before = hero.life.value;

      // The hero is on its left: walk on that way, out of the ring.
      walk(game, JoystickMoveDirectional.MOVE_LEFT);
      for (
        var i = 0;
        i < 60 && distanceToBoss(game) < forgeWarden.slamRadius + 12;
        i++
      ) {
        await pumpFrames(tester);
      }
      walk(game, JoystickMoveDirectional.IDLE);
      expect(boss.brain.state, BossState.slamWarning, reason: 'in time');
      expect(distanceToBoss(game), greaterThan(forgeWarden.slamRadius));

      await runUntil(tester, boss, BossState.recover, frames: 80);

      // It came down all the same, on nobody.
      expect(rings(game).single.hasLanded, isTrue);
      expect(hero.life.value, before);
    });

    testWidgets('is halved by a guard raised in time', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await untilSlamWarning(tester, game);
      final before = hero.life.value;

      // The guard lasts 0.6 s, so it goes up in the second half of the
      // one-second warning.
      for (var i = 0; i < 80 && boss.brain.slamProgress < 0.6; i++) {
        await pumpFrames(tester);
      }
      expect(
        boss.brain.state,
        BossState.slamWarning,
        reason: 'the warning was called off before the guard went up',
      );
      await tester.tap(touchButton('Defend'));
      await runUntil(tester, boss, BossState.recover, frames: 40);

      expect(hero.life.value, before - forgeWarden.slamDamage / 2);
    });

    testWidgets('is called off, ring and all, if the boss dies during the '
        'warning', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await untilSlamWarning(tester, game);
      await pumpFrames(tester, 10);
      final before = hero.life.value;

      wound(boss, 1000);
      await pumpFrames(tester, 80);

      // The kill is worth two levels to a new hero, and 10 life each. The
      // slam would have cost 25.
      expect(hero.life.value, before + 20);
      expect(rings(game).where((ring) => !ring.hasLanded), isEmpty);
    });
  });

  group('the second phase', () {
    testWidgets('starts at half life: the boss is enraged, faster, marked '
        'on its bar, and calls in two Blood Crawlers, once', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);
      final others = game.query<DungeonEnemy>().toSet();

      wound(boss, forgeWarden.maxLife / 2 - 1);
      await pumpFrames(tester, 3);
      expect(boss.brain.isEnraged, isFalse);
      expect(find.text('ENRAGED'), findsNothing);
      expect(game.query<DungeonEnemy>().toSet(), others);

      wound(boss, 1);
      expect(boss.life.value, forgeWarden.maxLife / 2);
      expect(boss.brain.isEnraged, isTrue);
      expect(boss.brain.speed, greaterThan(forgeWarden.speed));
      Set<DungeonEnemy> summoned() {
        return game.query<DungeonEnemy>().toSet().difference(others);
      }

      for (var i = 0; i < 200 && summoned().length < 2; i++) {
        await runFrames(tester, 1);
      }
      expect(find.text('ENRAGED'), findsOneWidget);
      expect(find.text('Forge Warden is enraged'), findsOneWidget);
      expect(summoned(), hasLength(2));
      expect(summoned().map((e) => e.type).toSet(), {bloodCrawler});
      for (final spawn in forgeWarden.summons) {
        final centre = Vector2(spawn.centreX(24), spawn.centreY(24));
        expect(
          summoned().where((e) => e.bodyCentre.distanceTo(centre) < 30),
          hasLength(1),
          reason: 'a crawler by (${spawn.tileX}, ${spawn.tileY})',
        );
      }

      // Further blows call nobody else.
      wound(boss, 50);
      await runFrames(tester, 30);
      expect(summoned(), hasLength(2));
    });

    testWidgets('its help reports to the page like any other enemy', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);
      final others = game.query<DungeonEnemy>().toSet();
      wound(boss, forgeWarden.maxLife / 2);
      Set<DungeonEnemy> summoned() {
        return game.query<DungeonEnemy>().toSet().difference(others);
      }

      for (var i = 0; i < 200 && summoned().length < 2; i++) {
        await runFrames(tester, 1);
      }

      final crawler = summoned().first;
      expect(crawler.onPickup, isNotNull);
      crawler.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
      await pumpFrames(tester, 2);

      expect(find.text('Blood Crawler defeated'), findsOneWidget);
    });
  });

  group('the leash', () {
    testWidgets('a boss in a fight does not follow the hero out into the '
        'corridor: it keeps back up its room, clear of the doorway, and '
        'stands still', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);

      await placeHero(tester, game, _corridor);
      expect(
        game.camera.visibleWorldRect.overlaps(boss.rectCollision),
        isTrue,
        reason: 'the boss has to be on screen for this to show anything',
      );
      var lowest = boss.bodyCentre.y;
      for (var i = 0; i < 400; i++) {
        await pumpFrames(tester);
        if (boss.bodyCentre.y > lowest) lowest = boss.bodyCentre.y;
      }

      // It came down the room towards the hero as far as the line it holds
      // while they are outside, four tiles short of the doorway, and never
      // further.
      expect(_holdBackLine, 13 * 24.0);
      expect(lowest, lessThanOrEqualTo(_holdBackLine + 0.01));
      expect(boss.bodyCentre.y, closeTo(_holdBackLine, 0.5));
      expect(boss.bodyCentre.x, closeTo(768, 14));
      expect(boss.brain.state, BossState.chase, reason: 'it has not given up');
      // There it stands. It does not tread the spot.
      final place = boss.position.clone();
      await pumpFrames(tester, 30);
      expect(boss.position, place);
      expect(boss.velocity, Vector2.zero());
      expect(heroOf(game).life.value, 100);
    });

    for (final (where, spot) in [
      ('the corridor', _corridor),
      ('the doorway', _doorway),
    ]) {
      testWidgets('a hero in $where cannot hit the boss from there, '
          'however long they swing', (tester) async {
        final game = await pumpGamePage(tester);
        final hero = heroOf(game);
        // A swing at nothing first, so the knight's sheet is decoded.
        hero.execAttack();
        await runFrames(tester, 40);
        final boss = await startFight(tester, game);

        await placeHero(tester, game, spot);
        await faceUp(tester, game);
        expect(
          _boss.arena.holds(spot.x, hero.rectCollision.center.dy),
          isFalse,
        );
        // Time for it to come as near as it is going to.
        await pumpFrames(tester, 300);
        expect(boss.brain.state, BossState.chase);

        // Eight blows up the room, at the rate the hero can strike.
        for (var i = 0; i < 8; i++) {
          hero.execAttack();
          await runFrames(tester, 30);
        }

        expect(boss.life.value, forgeWarden.maxLife);
        expect(hero.life.value, 100);
        // Nearer than that it would have been hit: the blow reaches 49 px
        // up from the middle of the hero, and lands on the box around the
        // boss.
        expect(
          hero.rectCollision.center.dy - 49,
          greaterThan(boss.rectAttackable().bottom + 20),
        );
      });
    }

    testWidgets('the doorway is left clear: a hero in the corridor can walk '
        'back into the room, and then the boss comes for them', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game);
      await placeHero(tester, game, _corridor);
      await pumpFrames(tester, 300);

      walk(game, JoystickMoveDirectional.MOVE_UP);
      for (var i = 0; i < 60 && hero.rectCollision.center.dy > 390; i++) {
        await pumpFrames(tester);
      }
      walk(game, JoystickMoveDirectional.IDLE);

      // Through the doorway, the whole body inside the room.
      expect(hero.rectCollision.bottom, lessThan(_boss.arena.bottom));
      await runUntil(tester, boss, BossState.windUp, frames: 200);
      expect(distanceToBoss(game), lessThanOrEqualTo(forgeWarden.reach));
    });

    testWidgets('a hero who steps out onto the sill during a wind-up is '
        'still struck, and after it the boss walks back up its room', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game);

      // Just inside the doorway. The boss comes right down to them.
      await placeHero(tester, game, Vector2(768, _boss.arena.bottom - 8));
      await runUntil(tester, boss, BossState.windUp, frames: 200);
      expect(boss.bodyCentre.y, greaterThan(_holdBackLine + 24));

      // A step back, out of the room and not out of the strike's reach.
      await placeHero(tester, game, Vector2(768, _boss.arena.bottom + 4));
      expect(_boss.arena.holds(768, hero.rectCollision.center.dy), isFalse);
      expect(boss.brain.state, BossState.windUp, reason: 'not called off');
      await runUntil(tester, boss, BossState.strike, frames: 60);
      expect(hero.life.value, 100 - forgeWarden.damage);

      // Further off down the corridor while it rests, out of range of a
      // slam. It does not come down to the doorway after them: it goes
      // back up the room, at a walk and not in one jump.
      await placeHero(tester, game, _corridor);
      await runUntil(tester, boss, BossState.chase, frames: 120);
      var last = boss.bodyCentre;
      var longestStep = 0.0;
      for (
        var i = 0;
        i < 300 && boss.bodyCentre.y > _holdBackLine + 0.01;
        i++
      ) {
        await pumpFrames(tester);
        final now = boss.bodyCentre;
        expect(now.y, lessThanOrEqualTo(last.y + 0.01), reason: 'frame $i');
        if (now.distanceTo(last) > longestStep) {
          longestStep = now.distanceTo(last);
        }
        last = now;
      }

      expect(boss.bodyCentre.y, closeTo(_holdBackLine, 0.5));
      expect(longestStep, greaterThan(0.5));
      expect(longestStep, lessThan(forgeWarden.speed * 0.016 * 1.5));
      expect(hero.life.value, 100 - forgeWarden.damage, reason: 'one blow');
    });

    testWidgets('a hero further down the corridor is let go, and picked up '
        'again on coming back', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);

      // Tile row 20, past the corridor: beyond the doorstep.
      await placeHero(tester, game, Vector2(768, 20 * 24 + 12));
      await pumpFrames(tester, 20);
      expect(boss.brain.state, BossState.idle);
      final place = boss.position.clone();
      await pumpFrames(tester, 60);
      expect(boss.position, place);
      // The fight is not over: the bar stays.
      expect(barName, findsOneWidget);

      await placeHero(tester, game, _lair + Vector2(0, 90));
      await pumpFrames(tester, 10);
      expect(boss.brain.state, isNot(BossState.idle));
    });

    testWidgets('a boss that is off screen and out of reach of a blow '
        'stays put, though the hero is near enough to be noticed', (
      tester,
    ) async {
      // A wide, short screen, as a phone held sideways has: the hero sees
      // less far up and down than the boss notices.
      tester.view.physicalSize = const Size(640, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = await pumpGamePage(tester);
      final boss = bossOf(game);

      await placeHero(tester, game, _lair - Vector2(0, 120));
      expect(
        game.camera.visibleWorldRect.overlaps(boss.rectCollision),
        isFalse,
      );
      expect(distanceToBoss(game), lessThan(forgeWarden.noticeRadius));
      final place = boss.position.clone();
      await pumpFrames(tester, 90);

      expect(boss.brain.state, BossState.idle);
      expect(boss.brain.hasEngaged, isFalse);
      expect(boss.position, place);
      expect(barName, findsNothing);
    });

    testWidgets('zoomed in on a wide screen, the boss wakes to a hero '
        'coming up the room before their blow can reach it', (tester) async {
      // A phone held sideways with the camera zoom at its highest: the
      // screen shows 58 px of the world either side of its middle, up and
      // down. The hero's blow reaches 49 px, and lands on a box that comes
      // 20 px down from the middle of the boss: 69 px in all.
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      settings.update(settings.value.copyWith(cameraZoom: 1.5));
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = bossOf(game);
      hero.execAttack();
      await runFrames(tester, 40);

      // Below the boss and a little to the left, clear of the fire vent on
      // tile (32, 14), with the boss off the top of the screen. Then a
      // real walk up towards it: the camera follows 16 px behind a hero on
      // the move, so they see less far ahead than behind.
      await placeHero(tester, game, _lair + Vector2(-16, 110));
      expect(boss.brain.hasEngaged, isFalse);
      expect(
        game.camera.visibleWorldRect.overlaps(boss.rectCollision),
        isFalse,
      );
      walk(game, JoystickMoveDirectional.MOVE_UP);
      for (var i = 0; i < 60 && !boss.brain.hasEngaged; i++) {
        await pumpFrames(tester);
      }
      walk(game, JoystickMoveDirectional.IDLE);

      // Awake, still off screen, and the hero not yet near enough to hit
      // it.
      expect(boss.brain.hasEngaged, isTrue);
      expect(boss.bodyCentre.distanceTo(_lair), lessThan(2));
      expect(
        game.camera.visibleWorldRect.overlaps(boss.rectCollision),
        isFalse,
      );
      expect(
        hero.rectCollision.center.dy - 49,
        greaterThan(boss.rectAttackable().bottom + 8),
      );
      expect(hero.direction, Direction.up);

      // It comes down for them, and the fight is an ordinary one.
      await runUntil(tester, boss, BossState.windUp, frames: 120);
      expect(boss.bodyCentre.y, greaterThan(_lair.y + 5));
      await strike(tester, game);
      expect(boss.life.value, forgeWarden.maxLife - 25);
    });

    testWidgets('gives up when the hero dies', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game, away: 125);
      await runUntil(tester, boss, BossState.chase, frames: 10);

      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await pumpFrames(tester, 3);
      final place = boss.position.clone();
      await pumpFrames(tester, 20);

      expect(boss.brain.state, BossState.idle);
      expect(boss.position, place);
    });
  });

  group('the death of the boss', () {
    testWidgets('is reported once, shakes the camera, leaves a potion, and '
        'the body fades without being in the hero\'s way', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final boss = await startFight(tester, game, away: 40);
      await runUntil(tester, boss, BossState.windUp, frames: 10);
      final onTheFloor = game.query<ItemPickup>().toSet();
      final whereItFell = boss.bodyCentre;

      wound(boss, 1000);
      // A second blow in the same frame finds nothing to kill.
      wound(boss, 1000);
      await pumpFrames(tester, 3);

      expect(boss.isDead, isTrue);
      expect(boss.brain.state, BossState.dead);
      expect(find.text(_openMessage), findsOneWidget);
      expect(
        game.camera.viewfinder.children.whereType<CameraShake>(),
        isNotEmpty,
      );
      final dropped = game.query<ItemPickup>().toSet().difference(onTheFloor);
      expect(dropped, hasLength(1));
      expect(dropped.single.item, healthPotion);

      // The hero walks straight through where it stood.
      final from = hero.position.x;
      walk(game, JoystickMoveDirectional.MOVE_RIGHT);
      await pumpFrames(tester, 30);
      walk(game, JoystickMoveDirectional.IDLE);
      expect(hero.position.x - from, greaterThan(45));
      expect(hero.rectCollision.center.dx, greaterThan(whereItFell.x - 5));
      // Unhurt: 100, and the 20 that the two levels the kill was worth add.
      expect(hero.life.value, 120);

      // Longer than an ordinary enemy takes, and then it is gone.
      expect(boss.isMounted, isTrue);
      for (var i = 0; i < 120 && boss.isMounted; i++) {
        await pumpFrames(tester);
      }
      expect(boss.isMounted, isFalse);
      expect(game.query<DungeonBoss>(), isEmpty);
    });
  });

  group('what the boss leaves behind', () {
    /// The Forge Warden, but for how likely it is to leave a potion.
    BossType wardenLeaving(double potionDropChance) {
      const b = forgeWarden;
      return BossType(
        name: b.name,
        idleAsset: b.idleAsset,
        walkAsset: b.walkAsset,
        maxLife: b.maxLife,
        damage: b.damage,
        speed: b.speed,
        noticeRadius: b.noticeRadius,
        reach: b.reach,
        windUpTime: b.windUpTime,
        recoverTime: b.recoverTime,
        potionDropChance: potionDropChance,
        xpReward: b.xpReward,
        scale: b.scale,
        bodyWidth: b.bodyWidth,
        bodyHeight: b.bodyHeight,
        hurtWidth: b.hurtWidth,
        hurtHeight: b.hurtHeight,
        slamDamage: b.slamDamage,
        slamRadius: b.slamRadius,
        slamRange: b.slamRange,
        slamWarningTime: b.slamWarningTime,
        slamRecoverTime: b.slamRecoverTime,
        slamCooldown: b.slamCooldown,
        firstSlamDelay: b.firstSlamDelay,
        enrageBelow: b.enrageBelow,
        enragedSpeedFactor: b.enragedSpeedFactor,
        enragedRecoverTime: b.enragedRecoverTime,
        enragedSlamCooldown: b.enragedSlamCooldown,
        spawnX: b.spawnX,
        spawnY: b.spawnY,
        arena: b.arena,
      );
    }

    /// Puts a second boss of [type] into the forge room, kills it, and
    /// returns what it left on the floor.
    Future<Set<ItemPickup>> leftBy(
      WidgetTester tester,
      BossType type, {
      Random? random,
    }) async {
      final game = await pumpGamePage(tester);
      final boss = DungeonBoss(type: type, onPickup: (_) {}, random: random);
      game.add(boss);
      for (var i = 0; i < 200 && !boss.isMounted; i++) {
        await runFrames(tester, 1);
      }
      expect(boss.isMounted, isTrue, reason: 'the boss did not load');
      final onTheFloor = game.query<ItemPickup>().toSet();

      wound(boss, 1000);
      await pumpFrames(tester, 3);

      expect(boss.isDead, isTrue);
      return game.query<ItemPickup>().toSet().difference(onTheFloor);
    }

    testWidgets('is what its numbers say: none from a boss whose chance of '
        'a potion is nought', (tester) async {
      expect(await leftBy(tester, wardenLeaving(0)), isEmpty);
    });

    testWidgets('is decided by the roll against that chance', (tester) async {
      final lucky = await leftBy(
        tester,
        wardenLeaving(0.5),
        random: _Roll(0.49),
      );
      expect(lucky.map((pickup) => pickup.item), [healthPotion]);
    });

    testWidgets('and an unlucky roll leaves nothing', (tester) async {
      expect(
        await leftBy(tester, wardenLeaving(0.5), random: _Roll(0.5)),
        isEmpty,
      );
    });
  });

  group('TRY AGAIN', () {
    testWidgets('during the fight brings the boss back whole, where it '
        'started, with the bar gone and the exit locked', (tester) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);
      wound(boss, 300);
      await pumpFrames(tester, 40);
      expect(barName, findsOneWidget);
      expect(boss.brain.isEnraged, isTrue);

      final retry = await dieAndRetry(tester, game);

      final again = bossOf(retry);
      expect(again, isNot(same(boss)));
      expect(again.life.value, forgeWarden.maxLife);
      expect(again.bodyCentre.distanceTo(_lair), lessThan(0.01));
      expect(again.brain.state, BossState.idle);
      expect(again.brain.hasEngaged, isFalse);
      expect(again.brain.isEnraged, isFalse);
      expect(barName, findsNothing);
      expect(find.text('ENRAGED'), findsNothing);
      expect(retry.query<LevelExit>().every((exit) => exit.locked), isTrue);
      // The crawlers it called in are gone with the old game.
      expect(
        retry.query<DungeonEnemy>(),
        hasLength(levelEnemySpawns[lastLevelIndex].length),
      );
      expect(find.text('100/100'), findsOneWidget);
    });

    testWidgets('after the boss was beaten locks the exit again', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final boss = await startFight(tester, game);
      wound(boss, 1000);
      await pumpFrames(tester, 3);
      expect(game.query<LevelExit>().any((exit) => exit.locked), isFalse);

      final retry = await dieAndRetry(tester, game);

      expect(bossOf(retry).isDead, isFalse);
      expect(retry.query<LevelExit>().every((exit) => exit.locked), isTrue);
      await placeHero(
        tester,
        retry,
        retry.query<LevelExit>().first.rectCollision.center.toVector2(),
      );
      await pumpFrames(tester, 30);
      expect(find.text('VICTORY'), findsNothing);
      expect(find.text(_lockedMessage), findsOneWidget);
    });

    testWidgets('a boss of the game that was replaced cannot reach the new '
        'one\'s bar or exit', (tester) async {
      final game = await pumpGamePage(tester);
      final old = await startFight(tester, game);

      final retry = await dieAndRetry(tester, game);
      old.onStatus!(statusOf(old));
      old.onDefeated!(forgeWarden);
      await pumpFrames(tester, 3);

      expect(barName, findsNothing);
      expect(find.text(_openMessage), findsNothing);
      expect(retry.query<LevelExit>().every((exit) => exit.locked), isTrue);
    });
  });

  testWidgets('reporting after the page is gone is ignored', (tester) async {
    final game = await pumpGamePage(tester);
    final boss = bossOf(game);
    final exit = game.query<LevelExit>().first;

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();

    expect(() => boss.onStatus!(statusOf(boss)), returnsNormally);
    expect(() => boss.onDefeated!(forgeWarden), returnsNormally);
    expect(() => exit.onLocked!(), returnsNormally);
  });
}

/// A die that always comes up [value].
class _Roll implements Random {
  _Roll(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}
