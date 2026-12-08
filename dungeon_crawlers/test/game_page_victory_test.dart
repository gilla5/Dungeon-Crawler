import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  /// Walks the hero onto the exit of the last level, as far as the page can
  /// tell.
  Future<void> reachExit(WidgetTester tester, BonfireGame game) async {
    game.query<LevelExit>().first.onExit();
    await runFrames(tester, 20);
    expect(find.text('VICTORY'), findsOneWidget);
  }

  testWidgets('winning stops the game, so nothing can hurt the winner', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);

    await reachExit(tester, game);

    expect(game.paused, isTrue);
  });

  testWidgets('the system back button does not close VICTORY', (tester) async {
    final game = await pumpGamePage(tester);
    await reachExit(tester, game);

    await tester.binding.handlePopRoute();
    await runFrames(tester, 20);

    expect(find.text('VICTORY'), findsOneWidget);
    expect(find.text('MAIN MENU'), findsOneWidget);
    expect(game.paused, isTrue);
  });

  testWidgets('a death reported after the win does not open YOU DIED', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    await reachExit(tester, game);

    heroOf(game).onDeath!();
    await runFrames(tester, 20);

    expect(find.text('YOU DIED'), findsNothing);
    expect(find.text('VICTORY'), findsOneWidget);
  });
}
