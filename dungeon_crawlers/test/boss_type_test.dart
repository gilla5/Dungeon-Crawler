import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dungeon_crawlers/enemies/boss_status.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/enemy_spawns.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:flutter_test/flutter_test.dart';

const _tile = 24.0;

/// How fast the hero walks, in pixels a second, at the default sensitivity.
const _heroSpeed = 108.0;

/// How far in front of the middle of its body a hero's blow reaches: 49
/// pixels for the Dark Knight and 53 for the taller characters.
const _heroReach = 53.0;

/// The same for a blow struck on the slant, which reaches further up or
/// across than a square one: Bonfire turns the box of the blow with the
/// hero, and tests the upright box around it. 23.5 pixels to its middle and
/// half of a 52.5 by 60 box, both at 45 degrees, come to 56.4.
const _heroSlantReach = 57.0;

void main() {
  group('a boss arena', () {
    const arena = BossArena(
      left: 100,
      top: 200,
      right: 500,
      bottom: 600,
      doorstep: 50,
      standOff: 80,
    );

    test('holds a hero inside the room', () {
      expect(arena.holdsHero(300, 400), isTrue);
      expect(arena.holdsHero(100, 200), isTrue);
      expect(arena.holdsHero(500, 600), isTrue);
    });

    test('holds a hero on the doorstep, and none beyond it', () {
      expect(arena.holdsHero(300, 650), isTrue);
      expect(arena.holdsHero(300, 650.5), isFalse);
      expect(arena.holdsHero(49.5, 400), isFalse);
      expect(arena.holdsHero(300, 149.5), isFalse);
      expect(arena.holdsHero(550.5, 400), isFalse);
    });

    test('keeps the whole of a body inside the room', () {
      // A body 20 wide and 10 tall.
      expect(arena.keepX(300, 20), 300);
      expect(arena.keepX(90, 20), 110);
      expect(arena.keepX(505, 20), 490);
      expect(arena.keepY(400, 10), 400);
      expect(arena.keepY(700, 10), 595);
      expect(arena.keepY(0, 10), 205);
    });

    test('has a hero in the room itself up to its edges, and not one on '
        'the doorstep', () {
      expect(arena.holds(300, 400), isTrue);
      expect(arena.holds(100, 200), isTrue);
      expect(arena.holds(500, 600), isTrue);
      expect(arena.holds(300, 600.5), isFalse);
      expect(arena.holds(300, 199.5), isFalse);
      expect(arena.holds(99.5, 400), isFalse);
      expect(arena.holds(500.5, 400), isFalse);
      // Still in the fight there, all the same.
      expect(arena.holdsHero(300, 600.5), isTrue);
    });

    test('lets a body up to the edge while the hero is in the room', () {
      expect(arena.keepY(700, 10, heroY: 400), 595);
      expect(arena.keepY(700, 10, heroY: 600), 595);
      expect(arena.keepY(0, 10, heroY: 200), 205);
      expect(arena.keepX(900, 20, heroX: 500), 490);
      expect(arena.keepX(0, 20, heroX: 100), 110);
    });

    test('keeps a body the stand-off back from the side the hero has gone '
        'out by, and from no other', () {
      // Out through the bottom.
      expect(arena.keepY(700, 10, heroY: 600.5), 520);
      expect(arena.keepY(560, 10, heroY: 640), 520);
      expect(arena.keepY(300, 10, heroY: 640), 300);
      expect(arena.keepY(0, 10, heroY: 640), 205);
      // Out through the top.
      expect(arena.keepY(0, 10, heroY: 199.5), 280);
      expect(arena.keepY(700, 10, heroY: 199.5), 595);
      // And through the sides.
      expect(arena.keepX(900, 20, heroX: 500.5), 420);
      expect(arena.keepX(0, 20, heroX: 500.5), 110);
      expect(arena.keepX(0, 20, heroX: 99.5), 180);
      expect(arena.keepX(900, 20, heroX: 99.5), 490);
    });

    test('never keeps a body further out than the edge allows, whatever '
        'the stand-off', () {
      const tight = BossArena(
        left: 100,
        top: 200,
        right: 500,
        bottom: 600,
        doorstep: 50,
        standOff: 2,
      );

      // Half the body is more than the stand-off: the body still fits.
      expect(tight.keepY(700, 10, heroY: 640), 595);
      expect(tight.keepX(0, 20, heroX: 50), 110);
    });
  });

  group('a boss status', () {
    const status = BossStatus(
      name: 'Tyrant',
      life: 120,
      maxLife: 480,
      enraged: true,
    );

    test('gives the share of life left, never outside 0 to 1', () {
      expect(status.fraction, 0.25);
      expect(
        const BossStatus(
          name: 'x',
          life: -5,
          maxLife: 10,
          enraged: false,
        ).fraction,
        0,
      );
      expect(
        const BossStatus(
          name: 'x',
          life: 50,
          maxLife: 10,
          enraged: false,
        ).fraction,
        1,
      );
      expect(
        const BossStatus(
          name: 'x',
          life: 5,
          maxLife: 0,
          enraged: false,
        ).fraction,
        0,
      );
    });

    test('equals another with the same values, so a bar is not redrawn for '
        'nothing', () {
      const same = BossStatus(
        name: 'Tyrant',
        life: 120,
        maxLife: 480,
        enraged: true,
      );
      const calmer = BossStatus(
        name: 'Tyrant',
        life: 120,
        maxLife: 480,
        enraged: false,
      );

      expect(status, same);
      expect(status.hashCode, same.hashCode);
      expect(status, isNot(calmer));
    });
  });

  group('the Forge Warden', () {
    const boss = forgeWarden;

    test('is called the Forge Warden and is drawn from the demon sheets, '
        'tall enough to tower over the Dark Knight', () {
      expect(boss.name, 'Forge Warden');
      expect(File('assets/images/${boss.idleAsset}').existsSync(), isTrue);
      expect(File('assets/images/${boss.walkAsset}').existsSync(), isTrue);
      expect(boss.idleAsset, contains('demon'));
      // The demon is 22 pixels tall in its sheet, drawn one pixel to the
      // world pixel at scale 1. The Dark Knight is 35.
      expect(22 * boss.scale, greaterThan(35 * 1.5));
    });

    test('is tougher and hits harder than any other enemy, and is worth '
        'more', () {
      for (final type in enemyTypes) {
        expect(boss.maxLife, greaterThan(type.maxLife * 3));
        expect(boss.damage, greaterThan(type.damage));
        expect(boss.slamDamage, greaterThan(type.damage));
        expect(boss.reach, greaterThan(type.reach));
        expect(boss.xpReward, greaterThan(type.xpReward));
      }
      expect(boss.slamDamage, greaterThan(boss.damage));
    });

    test('is slower than the hero even when enraged, so it can be outrun', () {
      expect(boss.speedWhen(enraged: false), lessThan(_heroSpeed));
      expect(boss.speedWhen(enraged: true), lessThan(_heroSpeed));
      expect(
        boss.speedWhen(enraged: true),
        greaterThan(boss.speedWhen(enraged: false)),
      );
    });

    test('enraged, it rests less and slams more often', () {
      expect(boss.enrageBelow, 0.5);
      expect(
        boss.recoverTimeWhen(enraged: true),
        lessThan(boss.recoverTimeWhen(enraged: false)),
      );
      expect(
        boss.slamCooldownWhen(enraged: true),
        lessThan(boss.slamCooldownWhen(enraged: false)),
      );
    });

    test('has a strike a hero can step back from or guard', () {
      // One step back clears it.
      final step = boss.strikeReach - boss.reach;
      expect(step / _heroSpeed, lessThan(boss.windUpTime / 2));
      // The wind-up is longer than a guard lasts, so the guard is timed.
      expect(boss.windUpTime, greaterThan(HeroCombat.defendWindow));
      expect(boss.damage * HeroCombat.defendedShare, 10);
    });

    test('has a slam that starts with the hero in the ring and leaves time '
        'to walk out of it', () {
      expect(boss.slamRange, lessThan(boss.slamRadius));
      expect(boss.slamRange, greaterThanOrEqualTo(boss.reach));
      // From the middle of the ring to its edge, at walking pace, with
      // more than a third of a second to see it coming.
      final walkOut = boss.slamRadius / _heroSpeed;
      expect(walkOut, lessThan(boss.slamWarningTime - 0.3));
      expect(boss.slamWarningTime, closeTo(1.0, 0.2));
      expect(boss.slamRadius, 3 * _tile);
    });

    test('leaves an opening after each attack that is worth a blow or two', () {
      expect(
        boss.recoverTimeWhen(enraged: false),
        greaterThanOrEqualTo(2 * HeroCombat.attackCooldown),
      );
      expect(
        boss.recoverTimeWhen(enraged: true),
        greaterThanOrEqualTo(HeroCombat.attackCooldown),
      );
      expect(
        boss.slamRecoverTime,
        greaterThanOrEqualTo(2 * HeroCombat.attackCooldown),
      );
    });

    test(
      'takes 20 blows from the Dark Knight, and 14 with the Ember Blade',
      () {
        expect((boss.maxLife / 25).ceil(), 20);
        expect((boss.maxLife / 35).ceil(), 14);
        // The weakest hero there is, bare-handed.
        expect((boss.maxLife / 20).ceil(), 24);
      },
    );

    test('always leaves a potion, and cannot be shoved', () {
      expect(boss.potionDropChance, 1);
      expect(boss.knockback, 0);
    });

    test('has a body that fits the two-tile gaps of the forge room with '
        'room to spare, and a larger box for blows to land on', () {
      expect(boss.bodyWidth, lessThanOrEqualTo(2 * _tile - 16));
      expect(boss.bodyHeight, lessThanOrEqualTo(2 * _tile - 16));
      expect(boss.hurtWidth, greaterThan(boss.bodyWidth));
      expect(boss.hurtHeight, greaterThan(boss.bodyHeight));
      // No wider than the drawn demon: 21 sheet pixels at 0.875 each.
      expect(boss.hurtWidth, lessThanOrEqualTo(21 * 0.875 * boss.scale));
      expect(boss.hurtHeight, lessThanOrEqualTo(22 * boss.scale));
    });

    test('starts inside its arena, on the line down the middle of it', () {
      final arena = boss.arena;

      expect(boss.spawnX, (arena.left + arena.right) / 2);
      expect(arena.keepX(boss.spawnX, boss.bodyWidth), boss.spawnX);
      expect(arena.keepY(boss.spawnY, boss.bodyHeight), boss.spawnY);
      expect(arena.holdsHero(boss.spawnX, boss.spawnY), isTrue);
    });

    test('cannot be hit by a hero it has given up on', () {
      // The boss can stand with its feet on the room's bottom edge, and the
      // box blows land on ends there. A hero beyond the doorstep must not
      // reach it.
      expect(boss.arena.doorstep, greaterThan(_heroReach + 10));
      // And it calls in help from inside its own room.
      for (final spawn in boss.summons) {
        expect(
          boss.arena.holdsHero(spawn.centreX(_tile), spawn.centreY(_tile)),
          isTrue,
        );
      }
    });

    test('keeps so far back from an edge the hero has gone out by that no '
        'blow from outside the room reaches it', () {
      final arena = boss.arena;
      // A hero just outside, striking square on or on the slant, at the
      // nearest side of the box blows land on.
      final furthestBlow =
          _heroSlantReach + [boss.hurtWidth, boss.hurtHeight].reduce(max) / 2;
      expect(arena.standOff, greaterThan(furthestBlow + 10));

      // Seen from the doorway, straight below it, the line it keeps
      // behind is the stand-off up the room from the bottom edge.
      final outside = arena.bottom + 1;
      final line = arena.keepY(arena.bottom, boss.bodyHeight, heroY: outside);
      expect(line, arena.bottom - arena.standOff);
      expect(
        outside - line - boss.hurtHeight / 2,
        greaterThan(_heroSlantReach),
      );
      // Where it starts is behind that line: a hero who looks in from the
      // doorway does not see it back away.
      expect(boss.spawnY, lessThanOrEqualTo(line));
      expect(
        arena.keepY(boss.spawnY, boss.bodyHeight, heroY: outside),
        boss.spawnY,
      );
      // And the doorway is clear: the gap under it is taller than a hero
      // or one of the crawlers it calls in.
      expect(
        arena.bottom - (line + boss.bodyHeight / 2),
        greaterThan(2 * _tile),
      );
    });

    test('a hero on the doorstep is still in the fight, so a blow the boss '
        'has begun is finished', () {
      final arena = boss.arena;
      final onTheSill = arena.bottom + _tile / 2;

      expect(arena.holds(boss.spawnX, onTheSill), isFalse);
      expect(arena.holdsHero(boss.spawnX, onTheSill), isTrue);
      // A strike wound up at a hero who then steps out can still reach
      // them there.
      expect(arena.doorstep, greaterThan(boss.strikeReach - boss.reach));
    });

    test('calls in two Blood Crawlers', () {
      expect(boss.summons.map((s) => s.type), [bloodCrawler, bloodCrawler]);
    });
  });

  group('the Forge Warden in the Molten Depths map', () {
    late Map<String, Set<(int, int)>> layers;
    late Set<(int, int)> solid;
    late Set<(int, int)> objects;

    setUpAll(() {
      final map = jsonDecode(
        File('assets/images/molten_depths/map.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      layers = {
        for (final layer
            in (map['layers'] as List).cast<Map<String, dynamic>>())
          layer['name'] as String: {
            for (final tile
                in (layer['tiles'] as List).cast<Map<String, dynamic>>())
              (tile['x'] as int, tile['y'] as int),
          },
      };
      solid = {...layers['Layer_1']!, ...layers['Lava']!, ...layers['Props']!};
      objects = {
        ...layers['Vents']!,
        ...layers['Exit']!,
        ...layers['Potions']!,
        ...layers['Weapons']!,
      };
    });

    bool isFloor((int, int) tile) {
      return layers['Base']!.contains(tile) && !solid.contains(tile);
    }

    test('starts on open floor with nothing solid within two tiles', () {
      const boss = forgeWarden;
      // It stands on the seam between two columns.
      final left = ((boss.spawnX - 1) / _tile).floor();
      final right = ((boss.spawnX + 1) / _tile).floor();
      final row = (boss.spawnY / _tile).floor();
      expect((left, right, row), (31, 32, 12));

      for (var x = left - 2; x <= right + 2; x++) {
        for (var y = row - 2; y <= row + 2; y++) {
          expect(isFloor((x, y)), isTrue, reason: '($x, $y) is not floor');
        }
      }
    });

    test('stands between the only way in and the exit', () {
      const boss = forgeWarden;
      final exits = layers['Exit']!;
      expect(exits, {(31, 5), (32, 5)});

      for (final exit in exits) {
        final y = exit.$2 * _tile + _tile / 2;
        expect(y, lessThan(boss.spawnY));
        expect(boss.arena.holdsHero(exit.$1 * _tile + _tile / 2, y), isTrue);
      }
      // The doorway: floor in the bottom wall, straight below the boss.
      final doorRow = (boss.arena.bottom / _tile).round();
      expect(doorRow, 17);
      expect(isFloor((31, doorRow)), isTrue);
      expect(isFloor((32, doorRow)), isTrue);
      expect(isFloor((30, doorRow)), isFalse);
      expect(isFloor((33, doorRow)), isFalse);
    });

    test('has an arena that is the forge room: every way out of it but the '
        'doorway is rock or lava', () {
      final arena = forgeWarden.arena;
      final left = (arena.left / _tile).round();
      final right = (arena.right / _tile).round() - 1;
      final top = (arena.top / _tile).round();
      final bottom = (arena.bottom / _tile).round() - 1;
      expect((left, top, right, bottom), (20, 3, 43, 16));

      final waysOut = <(int, int)>{
        for (var x = left - 1; x <= right + 1; x++) ...[
          if (isFloor((x, top - 1))) (x, top - 1),
          if (isFloor((x, bottom + 1))) (x, bottom + 1),
        ],
        for (var y = top; y <= bottom; y++) ...[
          if (isFloor((left - 1, y))) (left - 1, y),
          if (isFloor((right + 1, y))) (right + 1, y),
        ],
      };

      expect(waysOut, {(31, 17), (32, 17)});
    });

    test('calls its help onto open floor, clear on all sides and away from '
        'vents, pickups and the exit', () {
      for (final spawn in forgeWarden.summons) {
        for (var dx = -1; dx <= 1; dx++) {
          for (var dy = -1; dy <= 1; dy++) {
            final tile = (spawn.tileX + dx, spawn.tileY + dy);
            expect(isFloor(tile), isTrue, reason: '$tile is not floor');
            expect(objects.contains(tile), isFalse, reason: '$tile');
          }
        }
      }
    });

    test('shares the room with no other enemy at the start: the guards the '
        'level used to post there are what it calls in', () {
      final arena = forgeWarden.arena;
      for (final spawn in moltenDepthsEnemySpawns) {
        expect(
          arena.holdsHero(spawn.centreX(_tile), spawn.centreY(_tile)),
          isFalse,
          reason: '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY})',
        );
      }
    });
  });

  group('the Vault Keeper', () {
    const boss = vaultKeeper;

    test('is called the Vault Keeper and is drawn from the soldier sheets, '
        'tall enough to tower over the Dark Knight', () {
      expect(boss.name, 'Vault Keeper');
      expect(File('assets/images/${boss.idleAsset}').existsSync(), isTrue);
      expect(File('assets/images/${boss.walkAsset}').existsSync(), isTrue);
      expect(boss.idleAsset, contains('soldier'));
      expect(boss.walkAsset, contains('soldier'));
      // The soldier is 22 pixels tall in its sheet, as the demon is. The
      // Dark Knight is 35.
      expect(22 * boss.scale, greaterThan(35 * 1.5));
      expect(boss.scale, lessThan(forgeWarden.scale));
    });

    test('is tougher than any other enemy and worth more, and its slam is '
        'the hardest blow in The Night Vault', () {
      for (final type in enemyTypes) {
        expect(boss.maxLife, greaterThan(type.maxLife * 3));
        expect(boss.slamDamage, greaterThan(type.damage));
        expect(boss.reach, greaterThan(type.reach));
        expect(boss.xpReward, greaterThan(type.xpReward));
      }
      expect(boss.slamDamage, greaterThan(boss.damage));
    });

    test('is the lesser boss: less life, lighter blows, slower, and slams '
        'less often than the Forge Warden', () {
      expect(boss.maxLife, lessThan(forgeWarden.maxLife));
      expect(boss.damage, lessThan(forgeWarden.damage));
      expect(boss.slamDamage, lessThan(forgeWarden.slamDamage));
      expect(boss.speed, lessThan(forgeWarden.speed));
      expect(boss.windUpTime, greaterThan(forgeWarden.windUpTime));
      expect(boss.slamCooldown, greaterThan(forgeWarden.slamCooldown));
      expect(boss.xpReward, lessThan(forgeWarden.xpReward));
    });

    test('is slower than the hero even when enraged, so it can be outrun', () {
      expect(boss.speedWhen(enraged: false), lessThan(_heroSpeed));
      expect(boss.speedWhen(enraged: true), lessThan(_heroSpeed));
      expect(
        boss.speedWhen(enraged: true),
        greaterThan(boss.speedWhen(enraged: false)),
      );
    });

    test('enraged, it rests less and slams more often', () {
      expect(boss.enrageBelow, 0.5);
      expect(
        boss.recoverTimeWhen(enraged: true),
        lessThan(boss.recoverTimeWhen(enraged: false)),
      );
      expect(
        boss.slamCooldownWhen(enraged: true),
        lessThan(boss.slamCooldownWhen(enraged: false)),
      );
    });

    test('has a strike a hero can step back from or guard', () {
      final step = boss.strikeReach - boss.reach;
      expect(step / _heroSpeed, lessThan(boss.windUpTime / 2));
      expect(boss.windUpTime, greaterThan(HeroCombat.defendWindow));
      expect(boss.damage * HeroCombat.defendedShare, 8);
    });

    test('has a slam that starts with the hero in the ring and leaves time '
        'to walk out of it', () {
      expect(boss.slamRange, lessThan(boss.slamRadius));
      expect(boss.slamRange, greaterThanOrEqualTo(boss.reach));
      final walkOut = boss.slamRadius / _heroSpeed;
      expect(walkOut, lessThan(boss.slamWarningTime - 0.3));
      expect(boss.slamWarningTime, closeTo(1.0, 0.2));
      expect(boss.slamRadius, 3 * _tile);
    });

    test('leaves an opening after each attack that is worth a blow or two', () {
      expect(
        boss.recoverTimeWhen(enraged: false),
        greaterThanOrEqualTo(2 * HeroCombat.attackCooldown),
      );
      expect(
        boss.recoverTimeWhen(enraged: true),
        greaterThanOrEqualTo(HeroCombat.attackCooldown),
      );
      expect(
        boss.slamRecoverTime,
        greaterThanOrEqualTo(2 * HeroCombat.attackCooldown),
      );
    });

    test('takes 14 blows from the Dark Knight, and 17 from the weakest '
        'hero', () {
      expect((boss.maxLife / 25).ceil(), 14);
      expect((boss.maxLife / 20).ceil(), 17);
    });

    test('always leaves a potion, and cannot be shoved', () {
      expect(boss.potionDropChance, 1);
      expect(boss.knockback, 0);
    });

    test('has a body that fits the two-tile gaps between the pillars of the '
        'great hall with room to spare, and a larger box for blows', () {
      expect(boss.bodyWidth, lessThanOrEqualTo(2 * _tile - 16));
      expect(boss.bodyHeight, lessThanOrEqualTo(2 * _tile - 16));
      expect(boss.hurtWidth, greaterThan(boss.bodyWidth));
      expect(boss.hurtHeight, greaterThan(boss.bodyHeight));
      // No wider than the drawn soldier: 17 sheet pixels at 0.875 each.
      expect(boss.hurtWidth, lessThanOrEqualTo(17 * 0.875 * boss.scale));
      expect(boss.hurtHeight, lessThanOrEqualTo(22 * boss.scale));
    });

    test('starts inside its arena, on the line down the middle of it', () {
      final arena = boss.arena;

      expect(boss.spawnX, (arena.left + arena.right) / 2);
      expect(arena.keepX(boss.spawnX, boss.bodyWidth), boss.spawnX);
      expect(arena.keepY(boss.spawnY, boss.bodyHeight), boss.spawnY);
      expect(arena.holdsHero(boss.spawnX, boss.spawnY), isTrue);
    });

    test('cannot be hit by a hero it has given up on', () {
      expect(boss.arena.doorstep, greaterThan(_heroReach + 10));
      for (final spawn in boss.summons) {
        expect(
          boss.arena.holdsHero(spawn.centreX(_tile), spawn.centreY(_tile)),
          isTrue,
        );
      }
    });

    test('keeps so far back from an edge the hero has gone out by that no '
        'blow from outside the room reaches it', () {
      final arena = boss.arena;
      final furthestBlow =
          _heroSlantReach + [boss.hurtWidth, boss.hurtHeight].reduce(max) / 2;
      expect(arena.standOff, greaterThan(furthestBlow + 10));

      final outside = arena.bottom + 1;
      final line = arena.keepY(arena.bottom, boss.bodyHeight, heroY: outside);
      expect(line, arena.bottom - arena.standOff);
      expect(
        outside - line - boss.hurtHeight / 2,
        greaterThan(_heroSlantReach),
      );
      expect(boss.spawnY, lessThanOrEqualTo(line));
      expect(
        arena.keepY(boss.spawnY, boss.bodyHeight, heroY: outside),
        boss.spawnY,
      );
      expect(
        arena.bottom - (line + boss.bodyHeight / 2),
        greaterThan(2 * _tile),
      );
    });

    test('a hero on the doorstep is still in the fight, so a blow the boss '
        'has begun is finished', () {
      final arena = boss.arena;
      final onTheSill = arena.bottom + _tile / 2;

      expect(arena.holds(boss.spawnX, onTheSill), isFalse);
      expect(arena.holdsHero(boss.spawnX, onTheSill), isTrue);
      expect(arena.doorstep, greaterThan(boss.strikeReach - boss.reach));
    });

    test(
      'calls in the two Vault Sentries that used to guard the great hall',
      () {
        expect(boss.summons.map((s) => s.type), [vaultSentry, vaultSentry]);
        expect(boss.summons.map((s) => (s.tileX, s.tileY)), [
          (47, 34),
          (62, 34),
        ]);
      },
    );
  });

  group('the Vault Keeper in the Night Vault map', () {
    late Map<String, Set<(int, int)>> layers;
    late Set<(int, int)> solid;
    late Set<(int, int)> objects;

    setUpAll(() {
      final map = jsonDecode(
        File('assets/images/night_vault/map.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      layers = {
        for (final layer
            in (map['layers'] as List).cast<Map<String, dynamic>>())
          layer['name'] as String: {
            for (final tile
                in (layer['tiles'] as List).cast<Map<String, dynamic>>())
              (tile['x'] as int, tile['y'] as int),
          },
      };
      solid = {...layers['Layer_1']!, ...layers['Props']!};
      objects = {
        ...layers['SpikeTraps']!,
        ...layers['ToxicTraps']!,
        ...layers['Exit']!,
        ...layers['Potions']!,
      };
    });

    bool isFloor((int, int) tile) {
      return layers['Base']!.contains(tile) && !solid.contains(tile);
    }

    test('starts on open floor with nothing solid within a tile', () {
      // The hall's pillars stand in pairs two tiles either side of the
      // aisle it starts in, so two clear tiles all round, as the forge room
      // gives, cannot be had anywhere along it; its body is narrower than
      // the aisle.
      const boss = vaultKeeper;
      final left = ((boss.spawnX - 1) / _tile).floor();
      final right = ((boss.spawnX + 1) / _tile).floor();
      final row = (boss.spawnY / _tile).floor();
      expect((left, right, row), (54, 55, 15));
      expect(boss.bodyWidth, lessThan(2 * _tile));

      for (var x = left - 1; x <= right + 1; x++) {
        for (var y = row - 1; y <= row + 1; y++) {
          expect(isFloor((x, y)), isTrue, reason: '($x, $y) is not floor');
        }
      }
    });

    test('stands between the only way in and the exit', () {
      const boss = vaultKeeper;
      final exits = layers['Exit']!;
      expect(exits, {(54, 11), (55, 11)});

      for (final exit in exits) {
        final y = exit.$2 * _tile + _tile / 2;
        expect(y, lessThan(boss.spawnY));
        expect(boss.arena.holdsHero(exit.$1 * _tile + _tile / 2, y), isTrue);
      }
      // The doorway: the corridor that comes up into the bottom of the
      // hall, straight below the boss.
      final doorRow = (boss.arena.bottom / _tile).round();
      expect(doorRow, 46);
      expect(isFloor((54, doorRow)), isTrue);
      expect(isFloor((55, doorRow)), isTrue);
      expect(isFloor((53, doorRow)), isFalse);
      expect(isFloor((56, doorRow)), isFalse);
    });

    test('has an arena that is the great hall: every way out of it but the '
        'corridor in is wall', () {
      final arena = vaultKeeper.arena;
      final left = (arena.left / _tile).round();
      final right = (arena.right / _tile).round() - 1;
      final top = (arena.top / _tile).round();
      final bottom = (arena.bottom / _tile).round() - 1;
      expect((left, top, right, bottom), (36, 11, 73, 45));

      final waysOut = <(int, int)>{
        for (var x = left - 1; x <= right + 1; x++) ...[
          if (isFloor((x, top - 1))) (x, top - 1),
          if (isFloor((x, bottom + 1))) (x, bottom + 1),
        ],
        for (var y = top; y <= bottom; y++) ...[
          if (isFloor((left - 1, y))) (left - 1, y),
          if (isFloor((right + 1, y))) (right + 1, y),
        ],
      };

      expect(waysOut, {(54, 46), (55, 46)});
    });

    test('calls its help onto open floor, clear on all sides and away from '
        'traps, pickups and the exit', () {
      for (final spawn in vaultKeeper.summons) {
        for (var dx = -1; dx <= 1; dx++) {
          for (var dy = -1; dy <= 1; dy++) {
            final tile = (spawn.tileX + dx, spawn.tileY + dy);
            expect(isFloor(tile), isTrue, reason: '$tile is not floor');
            expect(objects.contains(tile), isFalse, reason: '$tile');
          }
        }
      }
    });

    test('shares the hall with no other enemy at the start: the guards the '
        'level used to post there are what it calls in', () {
      final arena = vaultKeeper.arena;
      for (final spawn in nightVaultEnemySpawns) {
        expect(
          arena.holdsHero(spawn.centreX(_tile), spawn.centreY(_tile)),
          isFalse,
          reason: '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY})',
        );
      }
    });
  });
}
