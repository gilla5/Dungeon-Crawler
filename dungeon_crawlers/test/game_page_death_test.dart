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
