import 'package:dungeon_crawlers/enemies/boss_brain.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:flutter_test/flutter_test.dart';

/// Round numbers, so the tests read without a calculator.
const _type = BossType(
  name: 'Test Tyrant',
  idleAsset: 'idle.png',
  walkAsset: 'walk.png',
  maxLife: 400,
  damage: 20,
  speed: 60,
  noticeRadius: 150,
  reach: 40,
  windUpTime: 0.5,
  recoverTime: 1.0,
  potionDropChance: 1,
  xpReward: 100,
  scale: 2,
  bodyWidth: 28,
  bodyHeight: 24,
  hurtWidth: 44,
  hurtHeight: 50,
  slamDamage: 30,
  slamRadius: 80,
  slamRange: 60,
  slamWarningTime: 1.0,
  slamRecoverTime: 1.5,
  slamCooldown: 5,
  firstSlamDelay: 2,
  enrageBelow: 0.5,
  enragedSpeedFactor: 1.5,
  enragedRecoverTime: 0.4,
  enragedSlamCooldown: 3,
  spawnX: 500,
  spawnY: 500,
  arena: BossArena(left: 0, top: 0, right: 1000, bottom: 1000, doorstep: 50),
);

const _frame = 1 / 60;

void main() {
  /// Runs [brain] for [seconds] with the hero [distance] away, and returns
  /// every attack that came down.
  List<BossBlow> run(
    BossBrain brain,
    double seconds, {
    required double distance,
    bool awake = true,
    bool heroInArena = true,
  }) {
    final blows = <BossBlow>[];
    final frames = (seconds / _frame).round();
    for (var i = 0; i < frames; i++) {
      final blow = brain.tick(
        _frame,
        distance: distance,
        awake: awake,
        heroInArena: heroInArena,
      );
      if (blow != null) blows.add(blow);
    }
    return blows;
  }

  /// Runs [brain] until it is in [state], for ten seconds at most, and
  /// returns how long that took and what came down meanwhile.
  (double, List<BossBlow>) runUntil(
    BossBrain brain,
    BossState state, {
    required double distance,
  }) {
    final blows = <BossBlow>[];
    var time = 0.0;
    while (brain.state != state && time < 10) {
      final blow = brain.tick(
        _frame,
        distance: distance,
        awake: true,
        heroInArena: true,
      );
      if (blow != null) blows.add(blow);
      time += _frame;
    }
    expect(brain.state, state);
    return (time, blows);
  }

  /// A brain that has noticed a hero [distance] away.
  BossBrain chasing({double distance = 120}) {
    final brain = BossBrain(_type);
    run(brain, _frame, distance: distance);
    expect(brain.state, BossState.chase);
    return brain;
  }

  /// A brain whose slam is due, chasing a hero who is out of its range.
  BossBrain slamDue() {
    final brain = chasing();
    run(brain, _type.firstSlamDelay + 0.1, distance: 120);
    expect(brain.state, BossState.chase);
    return brain;
  }

  group('noticing', () {
    test('a boss starts idle, unengaged, calm and not wanting to move', () {
      final brain = BossBrain(_type);

      expect(brain.state, BossState.idle);
      expect(brain.hasEngaged, isFalse);
      expect(brain.isEnraged, isFalse);
      expect(brain.wantsToMove, isFalse);
    });

    test('a hero outside the notice radius is ignored', () {
      final brain = BossBrain(_type);

      expect(run(brain, 3, distance: 150.5), isEmpty);

      expect(brain.state, BossState.idle);
      expect(brain.hasEngaged, isFalse);
    });

    test('a hero inside the notice radius starts the fight', () {
      final brain = BossBrain(_type);

      run(brain, _frame, distance: 150);

      expect(brain.state, BossState.chase);
      expect(brain.hasEngaged, isTrue);
      expect(brain.wantsToMove, isTrue);
    });

    test('a hit starts the fight with a boss that had not noticed', () {
      final brain = BossBrain(_type);

      brain.hurt(0.95);

      expect(brain.state, BossState.chase);
      expect(brain.hasEngaged, isTrue);
    });

    test('once the fight is on it comes for a hero however far away', () {
      final brain = chasing();

      run(brain, 3, distance: 900);

      expect(brain.state, BossState.chase);
    });
  });

  group('the leash', () {
    test('a hero outside the arena is ignored, right beside it or not', () {
      final brain = BossBrain(_type);

      expect(run(brain, 3, distance: 5, heroInArena: false), isEmpty);

      expect(brain.state, BossState.idle);
      expect(brain.hasEngaged, isFalse);
      expect(brain.wantsToMove, isFalse);
    });

    test('a boss that is not awake ignores a hero right beside it', () {
      final brain = BossBrain(_type);

      expect(run(brain, 3, distance: 5, awake: false), isEmpty);

      expect(brain.state, BossState.idle);
      expect(brain.hasEngaged, isFalse);
    });

    test('a hero who leaves the arena is let go, and the strike being wound '
        'up is called off', () {
      final brain = chasing(distance: 30);
      run(brain, 0.2, distance: 30);
      expect(brain.state, BossState.windUp);

      final blows = run(brain, 2, distance: 30, heroInArena: false);

      expect(blows, isEmpty);
      expect(brain.state, BossState.idle);
      expect(brain.wantsToMove, isFalse);
      expect(brain.windUpProgress, 0);
    });

    test('a slam being warned of is called off the same way', () {
      final brain = slamDue();
      run(brain, 0.5, distance: 50);
      expect(brain.state, BossState.slamWarning);

      final blows = run(brain, 2, distance: 50, heroInArena: false);

      expect(blows, isEmpty);
      expect(brain.state, BossState.idle);
      expect(brain.slamProgress, 0);
    });

    test('a boss that has fought picks the fight up again the moment the '
        'hero is back, from any distance', () {
      final brain = chasing();
      run(brain, 1, distance: 400, heroInArena: false);
      expect(brain.state, BossState.idle);

      run(brain, _frame, distance: 400);

      expect(brain.state, BossState.chase);
    });

    test('time outside the arena does not count towards the next slam', () {
      final brain = chasing();
      run(brain, 30, distance: 400, heroInArena: false);

      // Back, and in slam range: the slam is not due, so it strikes.
      run(brain, 0.1, distance: 30);

      expect(brain.state, BossState.windUp);
    });
  });

  group('the strike', () {
    test('a hero in reach is warned, struck for the strike damage, and '
        'then left alone while the boss recovers', () {
      final brain = chasing(distance: 40);

      var (time, blows) = runUntil(brain, BossState.windUp, distance: 40);
      expect(time, lessThan(0.05));
      expect(brain.wantsToMove, isFalse);

      (time, blows) = runUntil(brain, BossState.strike, distance: 40);
      expect(time, closeTo(_type.windUpTime, 0.02));
      expect(blows, hasLength(1));
      expect(blows.single.attack, BossAttack.strike);
      expect(blows.single.damage, _type.damage);
      expect(blows.single.hit, isTrue);

      (time, blows) = runUntil(brain, BossState.recover, distance: 40);
      expect(time, closeTo(BossBrain.strikeTime, 0.02));
      expect(blows, isEmpty);

      (time, blows) = runUntil(brain, BossState.chase, distance: 40);
      expect(time, closeTo(_type.recoverTime, 0.02));
      expect(blows, isEmpty);
    });

    test('a hero who steps out of its reach during the wind-up is missed', () {
      final brain = chasing(distance: 40);
      run(brain, 0.2, distance: 40);
      expect(brain.state, BossState.windUp);

      final blows = run(brain, 0.5, distance: _type.strikeReach + 1);

      expect(blows, hasLength(1));
      expect(blows.single.attack, BossAttack.strike);
      expect(blows.single.hit, isFalse);
      expect(blows.single.damage, 0);
      // It lunged at where the hero was, and has to recover all the same.
      expect(brain.state, isNot(BossState.chase));
    });

    test('the wind-up and the lunge report how far along they are', () {
      final brain = chasing(distance: 40);
      run(brain, _frame, distance: 40);
      expect(brain.windUpProgress, closeTo(0, 0.05));

      run(brain, _type.windUpTime / 2, distance: 40);
      expect(brain.windUpProgress, closeTo(0.5, 0.05));
      expect(brain.strikeProgress, 0);
      expect(brain.slamProgress, 0);

      runUntil(brain, BossState.strike, distance: 40);
      run(brain, BossBrain.strikeTime / 2, distance: 40);
      expect(brain.strikeProgress, closeTo(0.5, 0.1));
      expect(brain.windUpProgress, 0);
    });
  });

  group('choosing an attack', () {
    test('a fight opens with strikes: the first slam is not due yet', () {
      final brain = chasing(distance: 40);

      final blows = run(brain, _type.firstSlamDelay - 0.2, distance: 40);

      expect(blows, isNotEmpty);
      expect(blows.map((b) => b.attack).toSet(), {BossAttack.strike});
    });

    test('a slam that is due is chosen over a strike', () {
      final brain = slamDue();

      // Within reach of a strike as well as in range of a slam.
      run(brain, _frame, distance: 30);

      expect(brain.state, BossState.slamWarning);
      expect(brain.wantsToMove, isFalse);
    });

    test('a slam that is due waits for a hero who is out of its range', () {
      final brain = slamDue();

      run(brain, 3, distance: _type.slamRange + 1);
      expect(brain.state, BossState.chase);

      run(brain, _frame, distance: _type.slamRange);
      expect(brain.state, BossState.slamWarning);
    });

    test('left to it, the boss strikes, slams when the slam comes due, and '
        'does not slam again before the cooldown', () {
      final brain = chasing(distance: 40);
      final times = <BossAttack, List<double>>{
        BossAttack.strike: [],
        BossAttack.slam: [],
      };
      for (var time = 0.0; time < 16; time += _frame) {
        final blow = brain.tick(
          _frame,
          distance: 40,
          awake: true,
          heroInArena: true,
        );
        if (blow != null) times[blow.attack]!.add(time);
      }

      final slams = times[BossAttack.slam]!;
      final strikes = times[BossAttack.strike]!;
      expect(slams.length, greaterThanOrEqualTo(2));
      expect(strikes.length, greaterThan(slams.length));
      expect(strikes.first, lessThan(slams.first));
      // No sooner than due, plus the warning.
      expect(
        slams.first,
        greaterThanOrEqualTo(
          _type.firstSlamDelay + _type.slamWarningTime - 0.05,
        ),
      );
      for (var i = 1; i < slams.length; i++) {
        expect(
          slams[i] - slams[i - 1],
          greaterThanOrEqualTo(
            _type.slamCooldown + _type.slamWarningTime - 0.05,
          ),
        );
      }
      // The same every time: nothing in it is random.
      final again = chasing(distance: 40);
      final againSlams = <double>[];
      for (var time = 0.0; time < 16; time += _frame) {
        final blow = again.tick(
          _frame,
          distance: 40,
          awake: true,
          heroInArena: true,
        );
        if (blow?.attack == BossAttack.slam) againSlams.add(time);
      }
      expect(againSlams, slams);
    });
  });

  group('the slam', () {
    test('warns for the warning time, then hits a hero still inside the '
        'radius for the slam damage', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);
      expect(brain.state, BossState.slamWarning);

      final (time, blows) = runUntil(brain, BossState.recover, distance: 50);

      expect(time, closeTo(_type.slamWarningTime, 0.02));
      expect(blows, hasLength(1));
      expect(blows.single.attack, BossAttack.slam);
      expect(blows.single.damage, _type.slamDamage);
    });

    test('hits a hero on the very edge of the ring', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);

      final (_, blows) = runUntil(
        brain,
        BossState.recover,
        distance: _type.slamRadius,
      );

      expect(blows.single.hit, isTrue);
    });

    test('comes down all the same, and hits nobody, when the hero has left '
        'the ring', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);

      final (_, blows) = runUntil(
        brain,
        BossState.recover,
        distance: _type.slamRadius + 0.5,
      );

      expect(blows, hasLength(1));
      expect(blows.single.attack, BossAttack.slam);
      expect(blows.single.hit, isFalse);
      expect(blows.single.damage, 0);
    });

    test('where the hero was during the warning does not matter, only where '
        'they are as it comes down', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);
      // Outside for nearly all of the warning, back in for the end of it.
      run(brain, _type.slamWarningTime - 0.1, distance: 200);
      expect(brain.state, BossState.slamWarning);

      final (_, blows) = runUntil(brain, BossState.recover, distance: 50);

      expect(blows.single.hit, isTrue);
    });

    test('the warning reports how far along it is', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);
      expect(brain.slamProgress, closeTo(0, 0.05));

      run(brain, _type.slamWarningTime / 2, distance: 50);

      expect(brain.slamProgress, closeTo(0.5, 0.05));
      expect(brain.windUpProgress, 0);
    });

    test('leaves the boss standing for the slam recovery, longer than after '
        'a strike', () {
      final brain = slamDue();
      run(brain, _frame, distance: 50);
      runUntil(brain, BossState.recover, distance: 50);

      final (time, blows) = runUntil(brain, BossState.chase, distance: 50);

      expect(time, closeTo(_type.slamRecoverTime, 0.02));
      expect(_type.slamRecoverTime, greaterThan(_type.recoverTime));
      expect(blows, isEmpty);
    });
  });

  group('the second phase', () {
    test('does not start above half life', () {
      final brain = chasing();

      brain.hurt(0.51);

      expect(brain.isEnraged, isFalse);
      expect(brain.speed, _type.speed);
    });

    test('starts at half life, and makes the boss faster', () {
      final brain = chasing();

      brain.hurt(0.5);

      expect(brain.isEnraged, isTrue);
      expect(brain.speed, _type.speed * _type.enragedSpeedFactor);
    });

    test('does not end if the boss is somehow healed', () {
      final brain = chasing();
      brain.hurt(0.4);

      brain.hurt(0.9);

      expect(brain.isEnraged, isTrue);
    });

    test('is not started by the blow that kills', () {
      final brain = chasing();

      brain.hurt(0);

      expect(brain.isEnraged, isFalse);
    });

    test('shortens the rest after a strike', () {
      final brain = chasing(distance: 40);
      brain.hurt(0.4);
      runUntil(brain, BossState.recover, distance: 40);

      final (time, _) = runUntil(brain, BossState.chase, distance: 40);

      expect(time, closeTo(_type.enragedRecoverTime, 0.02));
    });

    test('brings the slams closer together', () {
      List<double> slamTimes({required bool enraged}) {
        final brain = chasing(distance: 40);
        if (enraged) brain.hurt(0.4);
        final times = <double>[];
        for (var time = 0.0; time < 20; time += _frame) {
          final blow = brain.tick(
            _frame,
            distance: 40,
            awake: true,
            heroInArena: true,
          );
          if (blow?.attack == BossAttack.slam) times.add(time);
        }
        return times;
      }

      final calm = slamTimes(enraged: false);
      final enraged = slamTimes(enraged: true);

      expect(enraged.length, greaterThan(calm.length));
      expect(enraged[1] - enraged[0], lessThan(calm[1] - calm[0]));
    });

    test('brings forward a slam that was further off than the rage allows', () {
      // A slam has just come down, so the next is a full cooldown away.
      final brain = slamDue();
      run(brain, _frame, distance: 50);
      runUntil(brain, BossState.recover, distance: 50);

      brain.hurt(0.4);
      final (time, _) = runUntil(brain, BossState.slamWarning, distance: 50);

      expect(time, lessThan(_type.slamCooldown - 0.5));
      expect(time, greaterThanOrEqualTo(_type.enragedSlamCooldown - 0.05));
    });
  });

  group('death', () {
    test('a dead boss does nothing more, whatever happens around it', () {
      final brain = chasing(distance: 40);
      run(brain, 0.2, distance: 40);
      expect(brain.state, BossState.windUp);

      brain.die();

      expect(brain.state, BossState.dead);
      expect(brain.wantsToMove, isFalse);
      expect(run(brain, 5, distance: 40), isEmpty);
      brain.hurt(0.3);
      expect(brain.state, BossState.dead);
      expect(brain.isEnraged, isFalse);
    });

    test('a boss killed during a slam warning never lands the slam', () {
      final brain = slamDue();
      run(brain, 0.5, distance: 50);
      expect(brain.state, BossState.slamWarning);

      brain.die();

      expect(run(brain, 3, distance: 50), isEmpty);
      expect(brain.slamProgress, 0);
    });
  });

  // Arithmetic on the real numbers, not play: what a fight with a boss
  // costs a hero who never moves, from the brain's own timetable.

  /// Fights [boss] until it is dead or [seconds] have passed, with a hero
  /// who stays in reach and lands a blow of [blow] whenever the cooldown
  /// allows, which is the most a hero can do. Returns the time it took and
  /// the damage the hero took.
  (double, double) fight(
    BossType boss, {
    required double blow,
    required bool guardStrikes,
    required bool leaveSlams,
    double seconds = 60,
  }) {
    final brain = BossBrain(boss);
    var life = boss.maxLife;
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
        distance: away ? boss.slamRadius + 10 : boss.reach,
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
        brain.hurt(life / boss.maxLife);
        nextBlow = time + HeroCombat.attackCooldown;
      }
      time += _frame;
    }
    return (time, taken);
  }

  group('the Forge Warden against a hero who stands and swings', () {
    test('unarmed and unguarded, the hero dies first', () {
      // 8.8 seconds and 105 life for the Dark Knight, who hits hardest.
      final (_, taken) = fight(
        forgeWarden,
        blow: 25,
        guardStrikes: false,
        leaveSlams: false,
      );

      expect(taken, greaterThan(100));
    });

    test('with the Ember Blade and unguarded, the hero wins only from near '
        'full life: the boss is not trivial', () {
      // 6.1 seconds and 65 life for the Dark Knight, 7 seconds and 85 life
      // for the others, before what the Blood Crawlers add.
      for (final (blow, cost) in [(35.0, 65.0), (30.0, 85.0)]) {
        final (time, taken) = fight(
          forgeWarden,
          blow: blow,
          guardStrikes: false,
          leaveSlams: false,
        );

        expect(time, greaterThan(6), reason: 'a blow of $blow');
        expect(taken, cost, reason: 'a blow of $blow');
      }
    });

    test('unarmed, guarding each strike and walking out of each slam, the '
        'hero wins with life to spare', () {
      for (final blow in [20.0, 25.0]) {
        final (time, taken) = fight(
          forgeWarden,
          blow: blow,
          guardStrikes: true,
          leaveSlams: true,
        );

        // 10 to 12 seconds, and 40 to 50 life, before what the two Blood
        // Crawlers add with their strikes of 6.
        expect(time, lessThan(15), reason: 'a blow of $blow');
        expect(taken, lessThanOrEqualTo(50), reason: 'a blow of $blow');
      }
    });
  });

  // The first boss teaches the guard without the Forge Warden's price for
  // skipping it. Blows of 20 and 25 are the weakest hero and the Dark
  // Knight at level 1, which is where a hero who runs past everything meets
  // it.
  group('the Vault Keeper against a hero who stands and swings', () {
    test('unarmed and unguarded, a level-1 hero wins, but with more than '
        'half their life gone before the two sentries it calls in strike', () {
      for (final (blow, cost) in [(20.0, 70.0), (25.0, 54.0)]) {
        final (time, taken) = fight(
          vaultKeeper,
          blow: blow,
          guardStrikes: false,
          leaveSlams: false,
        );

        expect(time, greaterThan(6), reason: 'a blow of $blow');
        expect(taken, cost, reason: 'a blow of $blow');
        expect(taken, lessThan(100), reason: 'a blow of $blow');
      }
    });

    test('unarmed, guarding each strike and walking out of each slam, the '
        'hero loses a quarter of their life at most', () {
      for (final blow in [20.0, 25.0]) {
        final (time, taken) = fight(
          vaultKeeper,
          blow: blow,
          guardStrikes: true,
          leaveSlams: true,
        );

        // 7 to 8 seconds, and 16 to 24 life.
        expect(time, lessThan(10), reason: 'a blow of $blow');
        expect(taken, lessThanOrEqualTo(25), reason: 'a blow of $blow');
      }
    });

    test('costs less than the Forge Warden however it is fought', () {
      for (final guard in [false, true]) {
        final (_, keeper) = fight(
          vaultKeeper,
          blow: 25,
          guardStrikes: guard,
          leaveSlams: guard,
        );
        final (_, warden) = fight(
          forgeWarden,
          blow: 25,
          guardStrikes: guard,
          leaveSlams: guard,
        );

        expect(keeper, lessThan(warden));
      }
    });
  });
}
