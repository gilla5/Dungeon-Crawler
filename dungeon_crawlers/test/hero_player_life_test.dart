import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('HUD life callback reports life after the hit', (tester) async {
    final reported = <double>[];
    final player = HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
      onLifeUpdate: (current, max) => reported.add(current),
    );

    player.life.handleAttack(AttackOriginEnum.WORLD, 5, 'trap');
    expect(reported.last, 95);

    player.life.handleAttack(AttackOriginEnum.WORLD, 95, 'trap');
    expect(reported.last, 0);
    expect(player.isDead, isTrue);
  });

  testWidgets('equipped weapon bonus adds to attack damage', (tester) async {
    final player = HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
    );
    expect(player.attackDamage, 25);

    player.weaponDamageBonus = 10;
    expect(player.attackDamage, 35);
  });
}
