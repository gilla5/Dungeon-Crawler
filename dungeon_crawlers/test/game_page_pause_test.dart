import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  testWidgets('the game is paused while settings are open', (tester) async {
    final game = await pumpGamePage(tester);
    expect(game.paused, isFalse);

    await tester.tap(find.byTooltip('Game Settings'));
    await runFrames(tester, 20);
    expect(find.byType(SettingsDialog), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.tap(find.byIcon(Icons.close));
    await runFrames(tester, 20);
    expect(find.byType(SettingsDialog), findsNothing);
    expect(game.paused, isFalse);
  });

  testWidgets('the game is paused while the quit prompt is open', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);

    await tester.tap(find.byTooltip('Quit to main menu'));
    await runFrames(tester, 20);
    expect(find.text('Leave dungeon?'), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.tap(find.text('CANCEL'));
    await runFrames(tester, 20);
    expect(find.text('Leave dungeon?'), findsNothing);
    expect(game.paused, isFalse);
  });

  testWidgets('the game is paused while the inventory is open', (tester) async {
    final game = await pumpGamePage(tester);

    await tester.tap(find.byTooltip('Inventory'));
    await runFrames(tester, 20);
    expect(game.paused, isTrue);

    await tester.tap(find.text('CLOSE'));
    await runFrames(tester, 20);
    expect(game.paused, isFalse);
  });

  testWidgets('a level that finishes loading under a dialog starts paused', (
    tester,
  ) async {
    final game = await pumpGamePage(
      tester,
      whileLoading: () async {
        await tester.tap(find.byTooltip('Game Settings'));
        await tester.pump();
      },
    );
    expect(find.byType(SettingsDialog), findsOneWidget);
    expect(game.paused, isTrue);

    await tester.tap(find.byIcon(Icons.close));
    await runFrames(tester, 20);
    expect(game.paused, isFalse);
  });
}
