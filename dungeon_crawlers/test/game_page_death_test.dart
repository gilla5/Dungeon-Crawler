import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  testWidgets('a death reported during a level opens YOU DIED', (tester) async {
    final game = await pumpGamePage(tester);

    heroOf(game).onDeath!();
    await runFrames(tester, 20);

    expect(find.text('YOU DIED'), findsOneWidget);
  });

  testWidgets('a fatal hit plays the death animation, then opens YOU DIED', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);

    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 5);
    expect(find.text('YOU DIED'), findsNothing, reason: 'animation first');
    expect(find.text('0/100'), findsOneWidget);

    // The death animation is 12 frames of 0.1 s.
    await runFrames(tester, 120);
    expect(find.text('YOU DIED'), findsOneWidget);
  });

  testWidgets('the system back button does not close YOU DIED, which would '
      'leave a stopped game and no way to try again', (tester) async {
    final game = await pumpGamePage(tester);
    heroOf(game).onDeath!();
    await runFrames(tester, 20);
    expect(find.text('YOU DIED'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await runFrames(tester, 20);

    expect(find.text('YOU DIED'), findsOneWidget);
    expect(game.paused, isTrue);

    // Its own buttons still close it.
    await tester.tap(find.text('TRY AGAIN'));
    final retry = await waitForNewGame(tester, after: game);
    expect(find.text('YOU DIED'), findsNothing);
    expect(retry.paused, isFalse);
    expect(find.text('100/100'), findsOneWidget);
  });

  testWidgets('a death reported after the page is gone is ignored', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    // Leave the game page, as quitting to the menu does.
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();

    expect(() => hero.onDeath!(), returnsNormally);
  });
}
