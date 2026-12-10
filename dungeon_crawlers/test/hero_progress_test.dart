import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('a new hero', () {
    test('is level 1 with no experience, 50 from level 2', () {
      final progress = HeroProgress();

      expect(progress.level, 1);
      expect(progress.xp, 0);
      expect(progress.xpForNextLevel, 50);
      expect(progress.fraction, 0);
      expect(progress.isMaxLevel, isFalse);
    });

    test('has the life every hero had before there were levels, and adds '
        'nothing to a blow', () {
      final progress = HeroProgress();

      expect(progress.maxLife, 100);
      expect(progress.damageBonus, 0);
    });
  });

  group('the curve', () {
    test('asks 50 more for each level: 50, 100, 150, 200, 250, 300, 350', () {
      expect(
        [for (var level = 1; level < 8; level++) HeroProgress.xpToNext(level)],
        [50, 100, 150, 200, 250, 300, 350],
      );
    });

    test('adds up to 50, 150, 300, 500, 750, 1050 and 1400 from the start '
        'of a run', () {
      expect(HeroProgress.totalXpFor(1), 0);
      expect(
        [
          for (var level = 2; level <= 8; level++)
            HeroProgress.totalXpFor(level),
        ],
        [50, 150, 300, 500, 750, 1050, 1400],
      );
    });

    test('stops at level 8, from which no experience leads anywhere', () {
      expect(HeroProgress.maxLevel, 8);
      expect(HeroProgress.xpToNext(8), 0);
    });

    test('gives the level a total has reached', () {
      expect(HeroProgress.levelFor(0), 1);
      expect(HeroProgress.levelFor(49), 1);
      expect(HeroProgress.levelFor(50), 2);
      expect(HeroProgress.levelFor(149), 2);
      expect(HeroProgress.levelFor(150), 3);
      expect(HeroProgress.levelFor(299), 3);
      expect(HeroProgress.levelFor(300), 4);
      expect(HeroProgress.levelFor(1399), 7);
      expect(HeroProgress.levelFor(1400), 8);
      expect(HeroProgress.levelFor(1000000), 8);
      expect(HeroProgress.levelFor(-5), 1);
    });

    test('treats a level that does not exist as the nearest that does', () {
      expect(HeroProgress.xpToNext(0), 50);
      expect(HeroProgress.xpToNext(-3), 50);
      expect(HeroProgress.xpToNext(99), 0);
      expect(HeroProgress.totalXpFor(0), 0);
      expect(HeroProgress.totalXpFor(99), 1400);
    });
  });

  group('what a level is worth', () {
    test('10 life each: 100 at level 1 and 170 at level 8', () {
      expect(
        [
          for (var level = 1; level <= 8; level++)
            HeroProgress.maxLifeAt(level),
        ],
        [100, 110, 120, 130, 140, 150, 160, 170],
      );
    });

    test('2 damage each: none at level 1 and 14 at level 8', () {
      expect(
        [
          for (var level = 1; level <= 8; level++)
            HeroProgress.damageBonusAt(level),
        ],
        [0, 2, 4, 6, 8, 10, 12, 14],
      );
    });

    test('a level that does not exist is worth what the nearest is', () {
      expect(HeroProgress.maxLifeAt(0), 100);
      expect(HeroProgress.maxLifeAt(50), 170);
      expect(HeroProgress.damageBonusAt(-1), 0);
      expect(HeroProgress.damageBonusAt(50), 14);
    });

    test('follows the hero as it levels', () {
      final progress = HeroProgress()..gainXp(150);

      expect(progress.level, 3);
      expect(progress.maxLife, 120);
      expect(progress.damageBonus, 4);
    });
  });

  group('gaining experience', () {
    test('short of a level adds up and gains none', () {
      final progress = HeroProgress();

      expect(progress.gainXp(10), 0);
      expect(progress.gainXp(18), 0);

      expect(progress.level, 1);
      expect(progress.xp, 28);
      expect(progress.fraction, closeTo(28 / 50, 1e-9));
    });

    test('exactly enough gains the level and starts the next from nought', () {
      final progress = HeroProgress()..gainXp(40);

      expect(progress.gainXp(10), 1);

      expect(progress.level, 2);
      expect(progress.xp, 0);
      expect(progress.xpForNextLevel, 100);
    });

    test('more than enough carries what is over into the next level', () {
      final progress = HeroProgress()..gainXp(40);

      expect(progress.gainXp(35), 1);

      expect(progress.level, 2);
      expect(progress.xp, 25);
    });

    test('one award can cross several levels: the boss\'s 150 takes a new '
        'hero to level 3', () {
      final progress = HeroProgress();

      expect(progress.gainXp(150), 2);

      expect(progress.level, 3);
      expect(progress.xp, 0);
    });

    test('and from part way: 425 and then 150 is level 5 with 75 over', () {
      final progress = HeroProgress();

      expect(progress.gainXp(425), 3);
      expect(progress.level, 4);
      expect(progress.xp, 125);

      expect(progress.gainXp(150), 1);
      expect(progress.level, 5);
      expect(progress.xp, 75);
    });

    test('of nought or less is ignored', () {
      final progress = HeroProgress()..gainXp(30);
      var notified = 0;
      progress.addListener(() => notified++);

      expect(progress.gainXp(0), 0);
      expect(progress.gainXp(-20), 0);
      expect(progress.gainXp(-1000), 0);

      expect(progress.level, 1);
      expect(progress.xp, 30);
      expect(notified, 0);
    });

    test('tells its listeners, once for each award', () {
      final progress = HeroProgress();
      var notified = 0;
      progress.addListener(() => notified++);

      progress.gainXp(10);
      progress.gainXp(150);

      expect(notified, 2);
    });
  });

  group('the highest level', () {
    test(
      'is where an award that would go past it stops, with nothing over',
      () {
        final progress = HeroProgress();

        expect(progress.gainXp(1000000), 7);

        expect(progress.level, 8);
        expect(progress.isMaxLevel, isTrue);
        expect(progress.xp, 0);
        expect(progress.xpForNextLevel, 0);
        expect(progress.fraction, 1);
      },
    );

    test('is reached by exactly the experience the curve adds up to', () {
      final short = HeroProgress()..gainXp(1399);
      expect(short.level, 7);
      expect(short.xp, 349);

      expect(short.gainXp(1), 1);
      expect(short.level, 8);
      expect(short.xp, 0);
    });

    test('gains nothing more: experience stops counting', () {
      final progress = HeroProgress(level: 8);
      var notified = 0;
      progress.addListener(() => notified++);

      expect(progress.gainXp(150), 0);

      expect(progress.level, 8);
      expect(progress.xp, 0);
      expect(progress.maxLife, 170);
      expect(progress.damageBonus, 14);
      expect(notified, 0);
    });
  });

  group('a snapshot', () {
    test('holds the level and the experience into it', () {
      final progress = HeroProgress()..gainXp(175);

      final snapshot = progress.snapshot();

      expect(snapshot.level, 3);
      expect(snapshot.xp, 25);
    });

    test('of a new hero is the default one', () {
      expect(HeroProgress().snapshot(), const ProgressSnapshot());
      expect(const ProgressSnapshot().level, 1);
      expect(const ProgressSnapshot().xp, 0);
    });

    test('equals another with the same numbers', () {
      const a = ProgressSnapshot(level: 3, xp: 25);

      expect(a, const ProgressSnapshot(level: 3, xp: 25));
      expect(a.hashCode, const ProgressSnapshot(level: 3, xp: 25).hashCode);
      expect(a, isNot(const ProgressSnapshot(level: 3, xp: 26)));
      expect(a, isNot(const ProgressSnapshot(level: 4, xp: 25)));
    });

    test('does not change when the hero goes on', () {
      final progress = HeroProgress()..gainXp(60);
      final snapshot = progress.snapshot();

      progress.gainXp(500);

      expect(snapshot, const ProgressSnapshot(level: 2, xp: 10));
    });

    test('puts the hero back where it was taken, and tells the listeners', () {
      final progress = HeroProgress()..gainXp(60);
      final snapshot = progress.snapshot();
      progress.gainXp(500);
      expect(progress.level, 5);
      var notified = 0;
      progress.addListener(() => notified++);

      progress.restore(snapshot);

      expect(progress.level, 2);
      expect(progress.xp, 10);
      expect(progress.maxLife, 110);
      expect(progress.damageBonus, 2);
      expect(progress.snapshot(), snapshot);
      expect(notified, 1);
    });

    test('starts a hero where it was taken', () {
      final progress = HeroProgress.fromSnapshot(
        const ProgressSnapshot(level: 4, xp: 125),
      );

      expect(progress.level, 4);
      expect(progress.xp, 125);
      expect(progress.snapshot(), const ProgressSnapshot(level: 4, xp: 125));
    });

    test('comes back the same from every state a hero can be in', () {
      for (var total = 0; total <= 1450; total += 7) {
        final progress = HeroProgress()..gainXp(total);
        final snapshot = progress.snapshot();

        expect(
          HeroProgress.fromSnapshot(snapshot).snapshot(),
          snapshot,
          reason: 'after $total XP',
        );
        expect(progress.level, HeroProgress.levelFor(total));
      }
    });
  });

  group('nonsense', () {
    test('a level below 1 is level 1', () {
      expect(HeroProgress(level: 0).level, 1);
      expect(HeroProgress(level: -7).level, 1);
    });

    test('a level above the highest is the highest, with no experience', () {
      final progress = HeroProgress(level: 99, xp: 40);

      expect(progress.level, 8);
      expect(progress.xp, 0);
    });

    test('experience below nought is nought', () {
      expect(HeroProgress(level: 2, xp: -30).xp, 0);
    });

    test('more experience than the level holds is one short of the next '
        'level: restoring never gains one', () {
      final progress = HeroProgress(level: 2, xp: 5000);

      expect(progress.level, 2);
      expect(progress.xp, 99);
    });

    test('in a snapshot is corrected the same way when restored', () {
      final progress = HeroProgress()..gainXp(60);

      progress.restore(const ProgressSnapshot(level: -1, xp: -1));
      expect(progress.snapshot(), const ProgressSnapshot());

      progress.restore(const ProgressSnapshot(level: 3, xp: 150));
      expect(progress.snapshot(), const ProgressSnapshot(level: 3, xp: 149));

      progress.restore(const ProgressSnapshot(level: 12, xp: 3));
      expect(progress.snapshot(), const ProgressSnapshot(level: 8));
    });
  });
}
