import 'package:dungeon_crawlers/enemies/boss_brain.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/enemy_spawns.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = 1 / 60;

int _worth(Iterable<EnemySpawn> spawns) {
  return spawns.fold(0, (sum, spawn) => sum + spawn.type.xpReward);
}

// Arithmetic on the real numbers, not play: what there is to earn in the
// two dungeons, the level that buys, and what that level does to the fight
// with the Forge Warden.
void main() {
  final vaultEnemies = _worth(nightVaultEnemySpawns);
  final vaultHelp = _worth(vaultKeeper.summons);

  /// Everything in The Night Vault: its enemies, the Vault Keeper and the
  /// two it calls in.
  final vault = vaultEnemies + vaultHelp + vaultKeeper.xpReward;
  final depths = _worth(moltenDepthsEnemySpawns);
  final help = _worth(forgeWarden.summons);

  /// What a hero has earned on reaching the Forge Warden, having fought
  /// everything on the way.
  final onArrival = vault + depths;

  /// The level that is.
  const arrivalLevel = 4;

  group('the experience there is to earn', () {
    test('is 281 in The Night Vault, with 36 from the two sentries the Vault '
        'Keeper calls in and 45 from the Keeper, and 154 in The Molten '
        'Depths before the boss', () {
      expect(vaultEnemies, 200);
      expect(vaultHelp, 36);
      expect(vaultKeeper.xpReward, 45);
      expect(vault, 281);
      expect(depths, 154);
      expect(onArrival, 435);
    });

    test('is 20 more from the two Blood Crawlers the boss calls in, and 150 '
        'from the boss: 605 in all', () {
      expect(help, 20);
      expect(forgeWarden.xpReward, 150);
      expect(onArrival + help + forgeWarden.xpReward, 605);
    });
  });

  group('the level a hero reaches', () {
    test('is 1 at the Forge Warden for one who ran past everything but the '
        'Vault Keeper, which has to die for the vault\'s exit to open', () {
      expect(HeroProgress.levelFor(vaultKeeper.xpReward), 1);
    });

    test('is 2 after the fifth enemy of The Night Vault: the first level-up '
        'comes early', () {
      final firstFour = _worth(nightVaultEnemySpawns.take(4));
      final firstFive = _worth(nightVaultEnemySpawns.take(5));

      expect(HeroProgress.levelFor(firstFour), 1);
      expect(HeroProgress.levelFor(firstFive), 2);
    });

    test(
      'is 3 at the end of The Night Vault for one who fought everything',
      () {
        expect(HeroProgress.levelFor(vault), 3);
      },
    );

    test('is 4 at the Forge Warden for one who fought everything', () {
      expect(HeroProgress.levelFor(onArrival), arrivalLevel);
    });

    test('is still 4 at the Forge Warden for one who left 125 XP standing, '
        'but 3 for one who left all four Orc Brutes', () {
      final brutes = _worth(
        [
          ...nightVaultEnemySpawns,
          ...moltenDepthsEnemySpawns,
        ].where((spawn) => spawn.type == orcBrute),
      );
      expect(brutes, 140);

      expect(HeroProgress.levelFor(onArrival - 125), arrivalLevel);
      expect(HeroProgress.levelFor(onArrival - brutes), 3);
    });

    test('does not rise during the fight: the boss\'s help is not worth a '
        'level to a hero who fought everything', () {
      expect(HeroProgress.levelFor(onArrival + help), arrivalLevel);
    });

    test('is 5 once the Forge Warden is dead, and that is the most a run '
        'can reach: the highest level is room to spare', () {
      final all = onArrival + help + forgeWarden.xpReward;

      expect(HeroProgress.levelFor(all), 5);
      expect(all, lessThan(HeroProgress.totalXpFor(6)));
      expect(HeroProgress.maxLevel, greaterThan(5));
    });

    test('is 3 for a new hero who kills only the two bosses', () {
      expect(
        HeroProgress.levelFor(vaultKeeper.xpReward + forgeWarden.xpReward),
        3,
      );
    });
  });

  group('a blow', () {
    final knight = defaultPlayableCharacter.attackStat;

    test('from a level-1 hero is what it was before there were levels', () {
      expect(
        HeroCombat.attackDamage(
          attackStat: knight,
          levelBonus: HeroProgress.damageBonusAt(1),
        ),
        25,
      );
      expect(
        HeroCombat.attackDamage(
          attackStat: knight,
          weaponBonus: emberBlade.damageBonus,
          levelBonus: HeroProgress.damageBonusAt(1),
        ),
        35,
      );
    });

    test('from the Dark Knight at level 4 does 31, and 41 with the Ember '
        'Blade', () {
      final bonus = HeroProgress.damageBonusAt(arrivalLevel);

      expect(
        HeroCombat.attackDamage(attackStat: knight, levelBonus: bonus),
        31,
      );
      expect(
        HeroCombat.attackDamage(
          attackStat: knight,
          weaponBonus: emberBlade.damageBonus,
          levelBonus: bonus,
        ),
        41,
      );
    });

    test('at level 4 kills a Vault Sentry in two where level 1 took three, '
        'and an Orc Brute in four where it took five', () {
      int blows(EnemyType type, int level) {
        final blow = HeroCombat.attackDamage(
          attackStat: knight,
          levelBonus: HeroProgress.damageBonusAt(level),
        );
        return (type.maxLife / blow).ceil();
      }

      expect(blows(vaultSentry, 1), 3);
      expect(blows(vaultSentry, arrivalLevel), 2);
      expect(blows(orcBrute, 1), 5);
      expect(blows(orcBrute, arrivalLevel), 4);
      expect(blows(bloodCrawler, 1), 2);
      expect(blows(bloodCrawler, arrivalLevel), 2);
    });
  });

  // The fight of test/boss_brain_test.dart, with the life and the blow of a
  // hero who arrives at level 4.
  group('the Forge Warden against a level-4 hero who stands and swings', () {
    /// Fights until the Warden is dead or [seconds] have passed, with a hero
    /// who stays in reach and lands a blow of [blow] whenever the cooldown
    /// allows, which is the most a hero can do. Returns the time it took and
    /// the damage the hero took.
    (double, double) fight({
      required double blow,
      required bool guardStrikes,
      required bool leaveSlams,
      double seconds = 60,
    }) {
      final brain = BossBrain(forgeWarden);
      var life = forgeWarden.maxLife;
      var taken = 0.0;
      var nextBlow = 0.0;
      var time = 0.0;
      while (life > 0 && time < seconds) {
        // A hero who leaves slams is out of the ring as each comes down,
        // and cannot hit the boss from there.
        final away =
            leaveSlams &&
            brain.state == BossState.slamWarning &&
            brain.slamProgress > 0.3;
        final landed = brain.tick(
          _frame,
          distance: away ? forgeWarden.slamRadius + 10 : forgeWarden.reach,
          awake: true,
          heroInArena: true,
        );
        if (landed != null) {
          final guarded = guardStrikes && landed.attack == BossAttack.strike;
          taken += guarded
              ? landed.damage * HeroCombat.defendedShare
              : landed.damage;
        }
        if (!away && time >= nextBlow) {
          life -= blow;
          brain.hurt(life / forgeWarden.maxLife);
          nextBlow = time + HeroCombat.attackCooldown;
        }
        time += _frame;
      }
      return (time, taken);
    }

    final life = HeroProgress.maxLifeAt(arrivalLevel);
    final bonus = HeroProgress.damageBonusAt(arrivalLevel);

    /// The blow of each kind of hero: the Dark Knight's 5 attack and the
    /// Soldier's 4 are the only two there are.
    final blows = {
      for (final stat in playableCharacters.map((c) => c.attackStat).toSet())
        stat: HeroCombat.attackDamage(attackStat: stat, levelBonus: bonus),
    };

    test('has 130 life and a blow of 31 or 26', () {
      expect(life, 130);
      expect(blows, {5: 31.0, 4: 26.0});
    });

    test('takes 16 blows from the Dark Knight where level 1 took 20, and 12 '
        'with the Ember Blade where it took 14', () {
      expect((forgeWarden.maxLife / 31).ceil(), 16);
      expect((forgeWarden.maxLife / 41).ceil(), 12);
    });

    test('unarmed and unguarded, the hero wins, with a third of its life or '
        'less left: at level 1 it died', () {
      // 7 seconds and 85 life for the Dark Knight; 8.4 seconds and 105 life
      // for the others, before what the Blood Crawlers add.
      for (final (stat, cost) in [(5, 85.0), (4, 105.0)]) {
        final (time, taken) = fight(
          blow: blows[stat]!,
          guardStrikes: false,
          leaveSlams: false,
        );

        expect(time, greaterThan(6.5), reason: 'attack $stat');
        expect(taken, cost, reason: 'attack $stat');
        expect(taken, lessThan(life), reason: 'attack $stat');
        expect(
          taken,
          greaterThanOrEqualTo(life * 0.65),
          reason: 'attack $stat',
        );
      }
    });

    test('with the Ember Blade and unguarded, it still costs half the '
        'hero\'s life: the boss is not trivial', () {
      // 5.1 seconds for the Dark Knight and 6.1 for the others, and 65 life
      // either way, before what the Blood Crawlers add with their strikes
      // of 6.
      for (final stat in blows.keys) {
        final (time, taken) = fight(
          blow: blows[stat]! + emberBlade.damageBonus,
          guardStrikes: false,
          leaveSlams: false,
        );

        expect(time, greaterThan(5), reason: 'attack $stat');
        expect(taken, 65, reason: 'attack $stat');
        expect(taken, life / 2, reason: 'attack $stat');
      }
    });

    test('unarmed, guarding each strike and walking out of each slam, the '
        'hero wins with most of its life', () {
      for (final stat in blows.keys) {
        final (time, taken) = fight(
          blow: blows[stat]!,
          guardStrikes: true,
          leaveSlams: true,
        );

        expect(time, lessThan(12), reason: 'attack $stat');
        expect(taken, lessThanOrEqualTo(40), reason: 'attack $stat');
      }
    });

    test('a level gained in the middle of the fight is 10 life: half of one '
        'of the boss\'s strikes, not a way out', () {
      expect(HeroProgress.lifePerLevel, 10);
      expect(
        HeroProgress.lifePerLevel,
        lessThanOrEqualTo(forgeWarden.damage / 2),
      );
    });
  });
}
