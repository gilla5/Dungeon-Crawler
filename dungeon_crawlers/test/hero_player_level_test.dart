import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/hero_combat.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HeroPlayer hero({
    double maxLife = 100,
    double levelDamageBonus = 0,
    void Function(double current, double max)? onLifeUpdate,
  }) {
    return HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
      maxLife: maxLife,
      levelDamageBonus: levelDamageBonus,
      onLifeUpdate: onLifeUpdate,
    );
  }

  group('attack damage', () {
    test('adds the level bonus to the stat and the weapon', () {
      expect(HeroCombat.attackDamage(attackStat: 5, levelBonus: 6), 31);
      expect(
        HeroCombat.attackDamage(attackStat: 4, weaponBonus: 10, levelBonus: 4),
        34,
      );
    });

    test('is unchanged by a level bonus of nought', () {
      expect(HeroCombat.attackDamage(attackStat: 5, levelBonus: 0), 25);
    });
  });

  group('a hero built at a level', () {
    testWidgets('has 100 life and no bonus unless told otherwise', (
      tester,
    ) async {
      final player = hero();

      expect(player.life.value, 100);
      expect(player.life.max, 100);
      expect(player.levelDamageBonus, 0);
      expect(player.attackDamage, 25);
      expect(player.isShowingLevelUp, isFalse);
    });

    testWidgets('starts whole at the life it is given, with the bonus it is '
        'given', (tester) async {
      final player = hero(maxLife: 130, levelDamageBonus: 6);

      expect(player.life.value, 130);
      expect(player.life.max, 130);
      expect(player.attackDamage, 31);
      expect(player.isShowingLevelUp, isFalse);
    });

    testWidgets('takes hits out of that life and reports them against it', (
      tester,
    ) async {
      final reported = <(double, double)>[];
      final player = hero(
        maxLife: 120,
        onLifeUpdate: (current, max) => reported.add((current, max)),
      );

      player.life.handleAttack(AttackOriginEnum.WORLD, 30, 'trap');

      expect(reported.last, (90.0, 120.0));
    });
  });

  group('a level gained', () {
    testWidgets('raises the most life, and the life the hero has by as '
        'much', (tester) async {
      final player = hero();
      player.life.handleAttack(AttackOriginEnum.WORLD, 35, 'trap');

      player.levelUp(maxLife: 110, damageBonus: 2);

      expect(player.life.max, 110);
      expect(player.life.value, 75);
      expect(player.attackDamage, 27);
      expect(player.isShowingLevelUp, isTrue);
      expect(player.isDead, isFalse);
    });

    testWidgets('two at once raise both by twice as much', (tester) async {
      final player = hero();
      player.life.handleAttack(AttackOriginEnum.WORLD, 99, 'trap');

      player.levelUp(maxLife: 120, damageBonus: 4);

      expect(player.life.max, 120);
      expect(player.life.value, 21);
      expect(player.attackDamage, 29);
    });

    testWidgets('tells the HUD the new life and the new most', (tester) async {
      final reported = <(double, double)>[];
      final player = hero(
        onLifeUpdate: (current, max) => reported.add((current, max)),
      );
      player.life.handleAttack(AttackOriginEnum.WORLD, 40, 'trap');

      player.levelUp(maxLife: 110, damageBonus: 2);

      expect(reported.last, (70.0, 110.0));
    });

    testWidgets('is not a hit, a heal, a death or a revival to anything '
        'listening to the hero\'s life', (tester) async {
      final player = hero();
      player.life.handleAttack(AttackOriginEnum.WORLD, 40, 'trap');
      final heard = <String>[];
      player.life
        ..onRemoveLifeListener((_) => heard.add('removed'))
        ..onRestoreLifeListener((_) => heard.add('restored'))
        ..onReceiveDamageListener((_, _, _) => heard.add('damaged'))
        ..onDieListener(() => heard.add('died'))
        ..onReviveListener(() => heard.add('revived'));

      player.levelUp(maxLife: 110, damageBonus: 2);

      expect(heard, isEmpty);
    });

    testWidgets('leaves the life alone when the most does not rise', (
      tester,
    ) async {
      final player = hero(maxLife: 110, levelDamageBonus: 2);
      player.life.handleAttack(AttackOriginEnum.WORLD, 50, 'trap');

      player.levelUp(maxLife: 110, damageBonus: 4);
      expect(player.life.value, 60);
      expect(player.life.max, 110);
      expect(player.attackDamage, 29);

      // Nor does it ever lower it.
      player.levelUp(maxLife: 100, damageBonus: 4);
      expect(player.life.value, 60);
      expect(player.life.max, 110);
    });

    testWidgets('keeps the weapon bonus', (tester) async {
      final player = hero()..weaponDamageBonus = 10;

      player.levelUp(maxLife: 110, damageBonus: 2);

      expect(player.attackDamage, 37);
    });

    testWidgets('lets a potion fill the hero to the new most', (tester) async {
      final player = hero();
      player.life.handleAttack(AttackOriginEnum.WORLD, 20, 'trap');
      player.levelUp(maxLife: 110, damageBonus: 2);
      expect(player.life.value, 90);

      player.life.add(30);

      expect(player.life.value, 110);
    });

    testWidgets('does nothing for a hero that has died', (tester) async {
      final reported = <(double, double)>[];
      final player = hero(
        onLifeUpdate: (current, max) => reported.add((current, max)),
      );
      player.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'trap');
      expect(player.isDead, isTrue);
      final before = reported.length;

      player.levelUp(maxLife: 110, damageBonus: 2);

      expect(player.isDead, isTrue);
      expect(player.life.value, 0);
      expect(player.life.max, 100);
      expect(player.attackDamage, 25);
      expect(player.isShowingLevelUp, isFalse);
      expect(reported, hasLength(before));
    });
  });
}
