import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HeroPlayer defendingPlayer(List<double> reported) {
    final player = HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
      onLifeUpdate: (current, max) => reported.add(current),
    );
    // Sets the defending flag at once; the animation load never finishes here.
    player.execDefend();
    return player;
  }

  testWidgets('defending halves a hit taken at full health', (tester) async {
    final reported = <double>[];
    final player = defendingPlayer(reported);

    player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');

    expect(player.life.value, 95);
    expect(reported.last, 95);
  });

  testWidgets('defending halves a hit taken below full health', (tester) async {
    final reported = <double>[];
    final player = defendingPlayer(reported);
    player.life.update(50);

    player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');

    expect(player.life.value, 45);
    expect(reported.last, 45);
  });

  testWidgets('a defended hit kills only if half of it is enough', (
    tester,
  ) async {
    final survivor = defendingPlayer([]);
    survivor.life.update(8);
    survivor.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');
    expect(survivor.life.value, 3);
    expect(survivor.isDead, isFalse);

    final reported = <double>[];
    final victim = defendingPlayer(reported);
    victim.life.update(5);
    victim.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');
    expect(victim.life.value, 0);
    expect(victim.isDead, isTrue);
    expect(reported.last, 0);
  });

  testWidgets('either Shift key defends', (tester) async {
    for (final key in [
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.shiftRight,
    ]) {
      final player = HeroPlayer(
        position: Vector2.zero(),
        character: defaultPlayableCharacter,
      );
      // What Bonfire's keyboard controller sends for a key that is no arrow.
      player.onJoystickAction(
        JoystickActionEvent(id: key, event: ActionEvent.DOWN),
      );

      player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');

      expect(player.life.value, 95, reason: '${key.debugName} did not defend');
    }
  });

  testWidgets('an undefended hit is taken in full', (tester) async {
    final player = HeroPlayer(
      position: Vector2.zero(),
      character: defaultPlayableCharacter,
    );

    player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');

    expect(player.life.value, 90);
  });
}
