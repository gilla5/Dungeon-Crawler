import 'package:dungeon_crawlers/enemies/enemy_brain.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:flutter_test/flutter_test.dart';

/// Round numbers, so the tests read without a calculator.
const _type = EnemyType(
  name: 'Test Dummy',
  idleAsset: 'idle.png',
  walkAsset: 'walk.png',
  maxLife: 50,
  damage: 10,
  speed: 60,
  noticeRadius: 100,
  reach: 30,
  windUpTime: 0.5,
  recoverTime: 1.0,
  potionDropChance: 0.25,
  xpReward: 5,
);

const _frame = 1 / 60;

void main() {
  /// A brain that has noticed a hero standing [distance] away.
  EnemyBrain chasing({double distance = 80}) {
    final brain = EnemyBrain(_type);
    brain.tick(_frame, distance: distance, awake: true);
    expect(brain.state, EnemyState.chase);
    return brain;
  }

  /// A brain that has just begun to wind up against a hero in reach.
  EnemyBrain windingUp() {
    final brain = chasing(distance: 30);
    brain.tick(_frame, distance: 30, awake: true);
    expect(brain.state, EnemyState.windUp);
    return brain;
  }

  /// Runs [brain] for [seconds] with the hero [distance] away and reports
  /// how many strikes landed.
  int run(EnemyBrain brain, double seconds, {required double distance}) {
    var hits = 0;
    final frames = (seconds / _frame).round();
    for (var i = 0; i < frames; i++) {
      if (brain.tick(_frame, distance: distance, awake: true)) hits++;
    }
    return hits;
  }

  group('noticing', () {
    test('an enemy starts idle and does not want to move', () {
      final brain = EnemyBrain(_type);

      expect(brain.state, EnemyState.idle);
      expect(brain.wantsToMove, isFalse);
    });

    test('a hero outside the notice radius is ignored', () {
      final brain = EnemyBrain(_type);

      run(brain, 2, distance: 100.5);

      expect(brain.state, EnemyState.idle);
    });

    test('a hero inside the notice radius is chased', () {
      final brain = EnemyBrain(_type);

      brain.tick(_frame, distance: 100, awake: true);

      expect(brain.state, EnemyState.chase);
      expect(brain.wantsToMove, isTrue);
    });

    test('an enemy that is not awake ignores a hero right beside it', () {
      final brain = EnemyBrain(_type);

      for (var i = 0; i < 120; i++) {
        expect(brain.tick(_frame, distance: 5, awake: false), isFalse);
      }

      expect(brain.state, EnemyState.idle);
    });

    test('a hit wakes an enemy that had not noticed the hero', () {
      final brain = EnemyBrain(_type);

      brain.provoke();

      expect(brain.state, EnemyState.chase);
    });
  });

  group('chasing', () {
    test('the chase goes on past the notice radius, up to the lose radius', () {
      final brain = chasing();

      run(brain, 1, distance: _type.loseRadius);
      expect(brain.state, EnemyState.chase);

      brain.tick(_frame, distance: _type.loseRadius + 1, awake: true);
      expect(brain.state, EnemyState.idle);
      expect(brain.wantsToMove, isFalse);
    });

    test('an enemy that falls asleep mid-chase stops at once', () {
      final brain = chasing();

      brain.tick(_frame, distance: 60, awake: false);

      expect(brain.state, EnemyState.idle);
      expect(brain.wantsToMove, isFalse);
    });

    test('the enemy keeps walking until the hero is within reach', () {
      final brain = chasing();

      brain.tick(_frame, distance: 30.5, awake: true);
      expect(brain.state, EnemyState.chase);

      brain.tick(_frame, distance: 30, awake: true);
      expect(brain.state, EnemyState.windUp);
      expect(brain.wantsToMove, isFalse);
    });
  });

  group('striking', () {
    test('nothing lands during the wind-up', () {
      final brain = windingUp();

      // Two frames short of the half second.
      for (var i = 0; i < 28; i++) {
        expect(brain.tick(_frame, distance: 30, awake: true), isFalse);
        expect(brain.state, EnemyState.windUp);
      }
    });

    test('the wind-up counts up from 0 to 1', () {
      final brain = windingUp();
      expect(brain.windUpProgress, 0);

      run(brain, 0.25, distance: 30);
      expect(brain.windUpProgress, closeTo(0.5, 0.05));

      run(brain, 0.2, distance: 30);
      expect(brain.windUpProgress, closeTo(0.9, 0.05));

      // It is 0 again once the wind-up is over.
      run(brain, 0.1, distance: 30);
      expect(brain.state, EnemyState.strike);
      expect(brain.windUpProgress, 0);
    });

    test('the strike lands once, as the wind-up ends', () {
      final brain = windingUp();

      final hits = run(brain, 0.55, distance: 30);

      expect(hits, 1);
      expect(brain.state, EnemyState.strike);
    });

    test('a hero who stepped out of the strike\'s reach is missed', () {
      final brain = windingUp();

      final hits = run(brain, 0.55, distance: _type.strikeReach + 1);

      expect(hits, 0);
      // The enemy still lunges, and still has to recover.
      expect(brain.state, EnemyState.strike);
    });

    test('a hero at the very end of the lunge is hit', () {
      final brain = windingUp();

      expect(run(brain, 0.55, distance: _type.strikeReach), 1);
    });

    test('the strike reaches a lunge further than the enemy stands off', () {
      expect(_type.strikeReach, _type.reach + EnemyType.lungeDistance);
    });

    test('the lunge is followed by the recovery, then the chase again', () {
      final brain = windingUp();
      run(brain, 0.5 + _frame, distance: 30);
      expect(brain.state, EnemyState.strike);
      expect(brain.strikeProgress, lessThan(0.3));

      run(brain, EnemyBrain.strikeTime + _frame, distance: 30);
      expect(brain.state, EnemyState.recover);
      expect(brain.strikeProgress, 0);
      expect(brain.wantsToMove, isFalse);

      // Still recovering just before the second is up.
      expect(run(brain, 0.9, distance: 30), 0);
      expect(brain.state, EnemyState.recover);

      // The hero has stepped back meanwhile, so it has to walk again.
      run(brain, 0.15, distance: 60);
      expect(brain.state, EnemyState.chase);
    });

    test('an enemy left alone with a hero in reach strikes again and '
        'again', () {
      final brain = chasing(distance: 30);

      // Each round is the wind-up, the lunge and the recovery: 1.65 s and a
      // frame or two between them.
      final hits = run(brain, 5.2, distance: 30);

      expect(hits, 3);
    });

    test('a strike is called off when the enemy can no longer act', () {
      final brain = windingUp();
      run(brain, 0.3, distance: 30);

      expect(brain.tick(_frame, distance: 30, awake: false), isFalse);
      expect(brain.state, EnemyState.idle);
      expect(brain.windUpProgress, 0);

      // It starts over when it wakes; the old wind-up is not resumed.
      brain.tick(_frame, distance: 30, awake: true);
      brain.tick(_frame, distance: 30, awake: true);
      expect(brain.state, EnemyState.windUp);
      expect(run(brain, 0.3, distance: 30), 0);
    });
  });

  group('being hit', () {
    test('an enemy is shoved back while walking, idle or recovering', () {
      expect(EnemyBrain(_type).canBeKnockedBack, isTrue);
      expect(chasing().canBeKnockedBack, isTrue);

      final recovering = windingUp();
      run(recovering, 0.5 + EnemyBrain.strikeTime + 0.2, distance: 30);
      expect(recovering.state, EnemyState.recover);
      expect(recovering.canBeKnockedBack, isTrue);
    });

    test('an enemy that has committed to a strike holds its ground', () {
      final brain = windingUp();
      expect(brain.canBeKnockedBack, isFalse);

      run(brain, 0.5 + _frame, distance: 30);
      expect(brain.state, EnemyState.strike);
      expect(brain.canBeKnockedBack, isFalse);
    });

    test('a hit does not interrupt a wind-up', () {
      final brain = windingUp();
      run(brain, 0.3, distance: 30);

      brain.provoke();

      expect(brain.state, EnemyState.windUp);
      expect(run(brain, 0.25, distance: 30), 1);
    });
  });

  group('dying', () {
    test('a dead enemy does nothing more, whatever the hero does', () {
      final brain = windingUp();

      brain.die();

      expect(brain.state, EnemyState.dead);
      expect(brain.wantsToMove, isFalse);
      expect(brain.canBeKnockedBack, isFalse);
      expect(run(brain, 3, distance: 10), 0);
      brain.provoke();
      expect(brain.tick(_frame, distance: 10, awake: false), isFalse);
      expect(brain.state, EnemyState.dead);
    });
  });

  group('the enemy types', () {
    test('there are at least three, with different names and sheets', () {
      expect(enemyTypes.length, greaterThanOrEqualTo(3));
      expect(
        enemyTypes.map((t) => t.name).toSet(),
        hasLength(enemyTypes.length),
      );
      expect(
        enemyTypes.map((t) => t.idleAsset).toSet(),
        hasLength(enemyTypes.length),
      );
    });

    test('they run from fast and frail to slow and tough', () {
      for (var i = 1; i < enemyTypes.length; i++) {
        final weaker = enemyTypes[i - 1];
        final tougher = enemyTypes[i];
        expect(tougher.maxLife, greaterThan(weaker.maxLife));
        expect(tougher.damage, greaterThan(weaker.damage));
        expect(tougher.speed, lessThan(weaker.speed));
        expect(tougher.windUpTime, greaterThan(weaker.windUpTime));
        expect(tougher.xpReward, greaterThan(weaker.xpReward));
      }
    });

    test('the hero can outrun every one of them', () {
      // The hero walks at 4.5 tiles a second.
      for (final type in enemyTypes) {
        expect(type.speed, lessThan(24 * 4.5), reason: type.name);
      }
    });

    test('none notices the hero from further than six tiles', () {
      // Walls exist only near the camera, and the tests that leave the hero
      // in a spawn room rely on the nearest enemy, nine tiles off, sleeping.
      for (final type in enemyTypes) {
        expect(type.noticeRadius, lessThanOrEqualTo(24 * 6), reason: type.name);
        expect(type.loseRadius, greaterThan(type.noticeRadius));
        expect(type.reach, lessThan(type.noticeRadius));
      }
    });

    test('every wind-up leaves time to step out of the strike', () {
      for (final type in enemyTypes) {
        final escape = EnemyType.lungeDistance / (24 * 4.5);
        expect(type.windUpTime, greaterThan(escape * 2), reason: type.name);
      }
    });

    test('the brute is too heavy to shove, and the lighter the enemy the '
        'further a blow sends it', () {
      expect(orcBrute.knockback, 0);
      expect(vaultSentry.knockback, greaterThan(0));
      expect(bloodCrawler.knockback, greaterThan(vaultSentry.knockback));
    });

    test('drop chances are probabilities', () {
      for (final type in enemyTypes) {
        expect(type.potionDropChance, inInclusiveRange(0, 1));
      }
    });
  });
}
