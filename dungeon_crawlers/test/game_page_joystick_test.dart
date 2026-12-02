import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  Iterable<Joystick> joysticks(BonfireGame game) {
    return game.queryHud<Joystick>().where((j) => !j.isRemoving);
  }

  testWidgets('hiding the joystick keeps the running game', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    expect(joysticks(game), hasLength(1));

    settings.update(settings.value.copyWith(showVirtualJoystick: false));
    await runFrames(tester);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    expect(heroOf(currentGame(tester)), same(hero));
    expect(joysticks(game), isEmpty);
  });

  testWidgets('showing the joystick again adds one that moves the hero', (
    tester,
  ) async {
    settings.update(settings.value.copyWith(showVirtualJoystick: false));
    final game = await pumpGamePage(tester);
    expect(joysticks(game), isEmpty);

    settings.update(settings.value.copyWith(showVirtualJoystick: true));
    await runFrames(tester);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    expect(joysticks(game), hasLength(1));
    expect(joysticks(game).single.containObserver(heroOf(game)), isTrue);
  });
}
