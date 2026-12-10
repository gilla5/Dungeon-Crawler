import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;
const _moltenDepths = 1;

// What the hero of a game that has been replaced reports must not reach the
// page, as nothing else of that game may: not its life, and not its death.
void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  /// Takes the Night Vault's exit and waits for the Molten Depths to load,
  /// with a new hero at full life.
  Future<void> leaveTheFirstLevel(WidgetTester tester, BonfireGame game) async {
    game.query<LevelExit>().first.onExit();
    await waitForNewGame(tester, after: game, levelIndex: _moltenDepths);
    expect(find.text('The Molten Depths'), findsOneWidget);
    expect(find.text('100/100'), findsOneWidget);
  }

  testWidgets('its life does not reach the health bar', (tester) async {
    final game = await pumpGamePage(tester, levelIndex: _nightVault);
    final old = heroOf(game);
    await leaveTheFirstLevel(tester, game);

    old.onLifeUpdate!(3, 100);
    await pumpFrames(tester, 2);

    expect(find.text('3/100'), findsNothing);
    expect(find.text('100/100'), findsOneWidget);
  });

  testWidgets('its first swing, still loading as it leaves, lands in no '
      'game and breaks nothing', (tester) async {
    final game = await pumpGamePage(tester, levelIndex: _nightVault);
    final old = heroOf(game);

    // The caches are empty, so the swing's sheet has to be decoded first;
    // the hero is gone before it is.
    old.execAttack();
    await leaveTheFirstLevel(tester, game);
    await runFrames(tester, 30);

    expect(tester.takeException(), isNull);
    expect(find.text('100/100'), findsOneWidget);
  });

  testWidgets('its death does not end the run', (tester) async {
    final game = await pumpGamePage(tester, levelIndex: _nightVault);
    final old = heroOf(game);
    await leaveTheFirstLevel(tester, game);

    old.onDeath!();
    await pumpFrames(tester, 2);

    expect(find.text('YOU DIED'), findsNothing);
    expect(currentGame(tester).paused, isFalse);
  });
}
