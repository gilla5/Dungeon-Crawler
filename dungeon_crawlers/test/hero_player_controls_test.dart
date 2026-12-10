import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

// Pins how big the hero is drawn, how fast it walks, and which action ids
// strike, guard and jump.
void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  HeroPlayer hero({
    PlayableCharacter character = defaultPlayableCharacter,
    double sensitivity = 1.0,
  }) {
    return HeroPlayer(
      position: Vector2.zero(),
      character: character,
      sensitivity: sensitivity,
    );
  }

  String label(Object id) =>
      id is LogicalKeyboardKey ? id.debugName! : 'action id $id';

  void press(HeroPlayer player, Object id, [ActionEvent? event]) {
    player.onJoystickAction(
      JoystickActionEvent(id: id, event: event ?? ActionEvent.DOWN),
    );
  }

  group('the sprite', () {
    test('of the knight, drawn in a 96x84 frame, is 3.5 tiles square', () {
      final size = hero().size;
      expect(size.x, closeTo(84, 0.001));
      expect(size.y, closeTo(84, 0.001));
    });

    for (final character in playableCharacters.where(
      (c) => c.textureWidth == 100 && c.textureHeight == 100,
    )) {
      test('of ${character.name}, drawn in a 100x100 frame, is scaled to '
          'match', () {
        final size = hero(character: character).size;
        expect(size.x, closeTo(87.5, 0.001));
        expect(size.y, closeTo(100, 0.001));
      });
    }
  });

  group('walking speed', () {
    test('is 4.5 tiles a second, times the sensitivity it starts with', () {
      expect(hero().speed, closeTo(108, 0.001));
      expect(hero(sensitivity: 0.5).speed, closeTo(54, 0.001));
      expect(hero(sensitivity: 2).speed, closeTo(216, 0.001));
    });

    testWidgets('follows the sensitivity setting while the game runs', (
      tester,
    ) async {
      final player = heroOf(await pumpGamePage(tester));
      expect(player.speed, closeTo(108, 0.001));

      settings.update(settings.value.copyWith(joystickSensitivity: 1.5));
      await runFrames(tester, 2);

      expect(player.speed, closeTo(162, 0.001));
    });
  });

  group('action ids', () {
    for (final id in <Object>[
      1,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.space.keyId,
    ]) {
      testWidgets('${label(id)} strikes', (tester) async {
        // In a game: once the swing's sheet is loaded, the blow needs one.
        final player = heroOf(await pumpGamePage(tester));
        final audio = audioOf(tester);

        press(player, id);
        // The swing sounds at the press.
        expect(audio.sounds, [Sfx.swordSwing]);
        await runFrames(tester, 30);
      });
    }

    for (final id in <Object>[
      2,
      LogicalKeyboardKey.shift,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.shiftRight,
      LogicalKeyboardKey.keyF,
      LogicalKeyboardKey.keyF.keyId,
    ]) {
      testWidgets('${label(id)} guards', (tester) async {
        useRecordingAudio(tester);
        final player = hero();
        press(player, id);

        player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');

        expect(player.life.value, 95);
      });
    }

    testWidgets('a key let go, or one with no action, neither strikes nor '
        'guards', (tester) async {
      final player = heroOf(await pumpGamePage(tester));
      final audio = audioOf(tester);

      press(player, LogicalKeyboardKey.space, ActionEvent.UP);
      press(player, LogicalKeyboardKey.shiftLeft, ActionEvent.UP);
      press(player, LogicalKeyboardKey.keyA);
      expect(audio.sounds, isEmpty);

      player.life.handleAttack(AttackOriginEnum.WORLD, 10, 'vent');
      expect(player.life.value, 90);
    });

    // A jump changes nothing but the animation, so it is seen the way the
    // facing test sees one: facing left, a sheet played once is mirrored.
    for (final id in <Object>[
      3,
      LogicalKeyboardKey.keyJ,
      LogicalKeyboardKey.keyJ.keyId,
    ]) {
      testWidgets('${label(id)} jumps', (tester) async {
        final player = heroOf(await pumpGamePage(tester));
        final stick = await tester.startGesture(const Offset(140, 460));
        await stick.moveBy(const Offset(-40, 0));
        await pumpFrames(tester, 5);
        await stick.up();
        await pumpFrames(tester, 2);
        expect(player.animation!.isFlipHorizontally, isTrue);
        expect(player.animation!.isFlipHorizontallyFastAnimation, isFalse);

        press(player, id);

        var played = false;
        for (var i = 0; i < 40 && !played; i++) {
          played = player.animation!.isFlipHorizontallyFastAnimation;
          if (!played) await runFrames(tester, 1);
        }
        expect(played, isTrue, reason: 'no jump was played');
      });
    }

    testWidgets('a key with no action plays nothing', (tester) async {
      final player = heroOf(await pumpGamePage(tester));
      final stick = await tester.startGesture(const Offset(140, 460));
      await stick.moveBy(const Offset(-40, 0));
      await pumpFrames(tester, 5);
      await stick.up();
      await pumpFrames(tester, 2);

      press(player, LogicalKeyboardKey.keyK);
      await runFrames(tester, 40);

      expect(player.animation!.isFlipHorizontallyFastAnimation, isFalse);
    });
  });
}
