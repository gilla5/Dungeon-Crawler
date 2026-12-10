import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = 1 / 60;

void main() {
  /// Advances [combat] by [seconds], a frame at a time as the game does.
  void run(HeroCombat combat, double seconds) {
    for (var t = 0.0; t < seconds - _frame / 2; t += _frame) {
      combat.tick(_frame);
    }
  }

  group('attack damage', () {
    test('is 5 for each point of the attack stat', () {
      expect(HeroCombat.attackDamage(attackStat: 5), 25);
      expect(HeroCombat.attackDamage(attackStat: 4), 20);
    });

    test('adds the weapon bonus', () {
      expect(HeroCombat.attackDamage(attackStat: 5, weaponBonus: 10), 35);
    });
  });

  group('attack cooldown', () {
    test('the first blow is free', () {
      final combat = HeroCombat();

      expect(combat.canAttack, isTrue);
      expect(combat.startAttack(), isTrue);
    });

    test('a second blow straight after the first is refused', () {
      final combat = HeroCombat()..startAttack();

      expect(combat.canAttack, isFalse);
      expect(combat.startAttack(), isFalse);
    });

    test('the next blow is allowed once the cooldown has run out', () {
      final combat = HeroCombat()..startAttack();

      run(combat, HeroCombat.attackCooldown - 0.05);
      expect(combat.startAttack(), isFalse);

      run(combat, 0.1);
      expect(combat.startAttack(), isTrue);
    });

    test('pressing during the cooldown does not push it back', () {
      final combat = HeroCombat()..startAttack();

      run(combat, 0.3);
      combat.startAttack();
      run(combat, 0.2);

      expect(combat.canAttack, isTrue);
    });

    test('a button mashed for ten seconds lands 21 to 23 blows, not '
        'hundreds', () {
      final combat = HeroCombat();
      var blows = 0;

      for (var t = 0.0; t < 10; t += _frame) {
        if (combat.startAttack()) blows++;
        combat.tick(_frame);
      }

      // One every 0.45 s, each a frame late at worst.
      expect(blows, inInclusiveRange(21, 23));
    });

    test('time does not pass without a tick, as when the game is paused', () {
      final combat = HeroCombat()..startAttack();

      expect(combat.canAttack, isFalse);
      expect(combat.canAttack, isFalse);
    });
  });

  group('defending', () {
    test('an unguarded hit is taken in full', () {
      expect(HeroCombat().damageTaken(10), 10);
    });

    test('a guarded hit is halved', () {
      final combat = HeroCombat()..startDefend();

      expect(combat.isDefending, isTrue);
      expect(combat.damageTaken(10), 5);
      expect(combat.damageTaken(18), 9);
    });

    test('the guard lasts its whole window and then drops', () {
      final combat = HeroCombat()..startDefend();

      run(combat, HeroCombat.defendWindow - 0.05);
      expect(combat.isDefending, isTrue);

      run(combat, 0.1);
      expect(combat.isDefending, isFalse);
      expect(combat.damageTaken(10), 10);
    });

    test('a hit does not use the guard up', () {
      final combat = HeroCombat()..startDefend();

      expect(combat.damageTaken(10), 5);
      expect(combat.damageTaken(10), 5);
      expect(combat.isDefending, isTrue);
    });

    test('pressing again while guarding does not extend the guard', () {
      final combat = HeroCombat()..startDefend();

      run(combat, 0.4);
      expect(combat.startDefend(), isFalse);
      run(combat, 0.25);

      expect(combat.isDefending, isFalse);
    });

    test('the guard cannot be raised again until the recovery is over', () {
      final combat = HeroCombat()..startDefend();
      run(combat, HeroCombat.defendWindow + 0.02);
      expect(combat.isDefending, isFalse);

      expect(combat.canDefend, isFalse);
      expect(combat.startDefend(), isFalse);

      run(combat, HeroCombat.defendRecovery + 0.02);
      expect(combat.startDefend(), isTrue);
      expect(combat.isDefending, isTrue);
    });

    test('a mashed guard is down for part of every second', () {
      final combat = HeroCombat();
      var guarded = 0;
      var frames = 0;

      for (var t = 0.0; t < 10; t += _frame) {
        combat.startDefend();
        if (combat.isDefending) guarded++;
        frames++;
        combat.tick(_frame);
      }

      // 0.6 s up, 0.4 s down.
      expect(guarded / frames, closeTo(0.6, 0.03));
    });

    test('guarding and attacking do not get in each other\'s way', () {
      final combat = HeroCombat();

      expect(combat.startDefend(), isTrue);
      expect(combat.startAttack(), isTrue);
      expect(combat.isDefending, isTrue);
    });
  });
}
