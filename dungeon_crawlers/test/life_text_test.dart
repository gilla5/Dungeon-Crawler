import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/hud/life_text.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  group('lifeText', () {
    test('writes whole life as it is', () {
      expect(lifeText(100, 100), '100/100');
      expect(lifeText(40, 110), '40/110');
    });

    test('rounds a part-spent point up', () {
      expect(lifeText(87.5, 100), '88/100');
      expect(lifeText(0.5, 100), '1/100');
    });

    test('writes 0 only for no life at all', () {
      expect(lifeText(0, 100), '0/100');
    });
  });

  // A guarded hit takes a fraction of a blow, so life can be 0.5. Written
  // as 0 it reads as dead while the hero still stands.
  group('a hero alive with less than 1 life', () {
    testWidgets('is written as 1 on the health panel, not 0', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);

      hero.life.handleAttack(AttackOriginEnum.WORLD, 99.5, 'test');
      await pumpFrames(tester, 2);

      expect(hero.isDead, isFalse);
      expect(find.text('1/100'), findsOneWidget);
      expect(find.text('0/100'), findsNothing);
    });

    testWidgets('is written as 1 in the inventory', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: InventoryPanel(
            inventory: Inventory(),
            currentLife: () => 0.5,
            maxLife: () => 100,
            attackDamage: () => 25,
            onUsePotion: () {},
          ),
        ),
      );

      expect(find.text('Health: 1/100'), findsOneWidget);
    });
  });

  testWidgets('a part-spent life point is still shown as a whole one', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);

    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 12.5, 'test');
    await pumpFrames(tester, 2);

    expect(find.text('88/100'), findsOneWidget);
  });
}
