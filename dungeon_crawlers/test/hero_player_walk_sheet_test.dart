import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  // A hero with no run sheet walks with its walk sheet, and that sheet has
  // walkFrames frames, whatever runFrames says. Every hero has 8 of each
  // today, so this one is the Soldier with a run count that differs.
  final soldier = playableCharacters[1];
  final walker = PlayableCharacter(
    id: 'walker',
    name: soldier.name,
    description: soldier.description,
    idleAsset: soldier.idleAsset,
    walkAsset: soldier.walkAsset,
    accentColor: soldier.accentColor,
    attackStat: soldier.attackStat,
    speedStat: soldier.speedStat,
    defenseStat: soldier.defenseStat,
    idleFrames: soldier.idleFrames,
    walkFrames: soldier.walkFrames,
    runFrames: 3,
  );

  testWidgets('a hero with no run sheet walks through every frame of its '
      'walk sheet', (tester) async {
    expect(soldier.runAsset, isNull);
    expect(soldier.walkFrames, 8);
    final hero = heroOf(await pumpGamePage(tester, character: walker));

    var highest = 0;
    for (final directional in [
      JoystickMoveDirectional.MOVE_RIGHT,
      JoystickMoveDirectional.MOVE_LEFT,
    ]) {
      hero.onJoystickChangeDirectional(
        JoystickDirectionalEvent(directional: directional),
      );
      for (var i = 0; i < 60; i++) {
        await pumpFrames(tester);
        final animation = hero.animation!;
        if (animation.currentType == SimpleAnimationEnum.runRight ||
            animation.currentType == SimpleAnimationEnum.runLeft) {
          if (animation.currentIndex > highest) {
            highest = animation.currentIndex;
          }
        }
      }
    }

    expect(highest, soldier.walkFrames - 1);
  });
}
