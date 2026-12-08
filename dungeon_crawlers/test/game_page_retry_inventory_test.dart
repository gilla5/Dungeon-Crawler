import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  Badge potionBadge(WidgetTester tester) =>
      tester.widget<Badge>(find.byType(Badge));

  /// Runs frames until the page shows a different, loaded game than [after].
  Future<BonfireGame> waitForNewGame(
    WidgetTester tester, {
    required BonfireGame after,
  }) async {
    bool ready() {
      final game = currentGame(tester);
      return !identical(game, after) &&
          game.isLoaded &&
          (game.player?.isMounted ?? false) &&
          game.query<LevelExit>().isNotEmpty;
    }

    for (var i = 0; i < 600 && !ready(); i++) {
      await runFrames(tester, 1);
    }
    expect(ready(), isTrue, reason: 'the retry did not finish loading');
    await runFrames(tester, 10);
    return currentGame(tester);
  }

  testWidgets('TRY AGAIN in the first level takes back what was picked up '
      'in it', (tester) async {
    final game = await pumpGamePage(tester, levelIndex: _nightVault);
    final hero = heroOf(game);

    // Walk onto the Night Vault's one potion.
    final pickup = game.query<ItemPickup>().first;
    hero.position +=
        pickup.rectCollision.center.toVector2() -
        hero.rectCollision.center.toVector2();
    for (var i = 0; i < 60 && pickup.isMounted; i++) {
      await pumpFrames(tester);
    }
    await pumpFrames(tester, 2);
    expect(potionBadge(tester).isLabelVisible, isTrue);

    // Die and retry.
    hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 12);
    for (var i = 0; i < 200 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await pumpFrames(tester);
    }
    await tester.tap(find.text('TRY AGAIN'));
    final retry = await waitForNewGame(tester, after: game);

    // The potion is back on the floor, so it must not also be carried:
    // every death would otherwise add one.
    expect(retry.query<ItemPickup>(), hasLength(1));
    expect(potionBadge(tester).isLabelVisible, isFalse);
  });
}
