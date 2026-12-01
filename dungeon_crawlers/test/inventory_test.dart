import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Inventory', () {
    test('a potion heals 30 and is used up', () {
      final inventory = Inventory()..add(healthPotion);

      expect(inventory.usePotion(currentLife: 50, maxLife: 100), 30);
      expect(inventory.potions, 0);
      expect(inventory.usePotion(currentLife: 50, maxLife: 100), 0);
    });

    test('a potion is not spent at full life or when dead', () {
      final inventory = Inventory()..add(healthPotion);

      expect(inventory.usePotion(currentLife: 100, maxLife: 100), 0);
      expect(inventory.usePotion(currentLife: 0, maxLife: 100), 0);
      expect(inventory.potions, 1);
    });

    test('equipping a carried weapon sets the damage bonus', () {
      final inventory = Inventory();

      inventory.equip(emberBlade);
      expect(inventory.damageBonus, 0, reason: 'not carried yet');

      inventory.add(emberBlade);
      expect(inventory.damageBonus, 0, reason: 'carried but not equipped');
      expect(inventory.carriedWeapons, [emberBlade]);

      inventory.equip(emberBlade);
      expect(inventory.damageBonus, 10);
      expect(inventory.carriedWeapons, isEmpty);

      inventory.unequip();
      expect(inventory.damageBonus, 0);
      expect(inventory.carriedWeapons, [emberBlade]);
    });

    test('picking up the same weapon twice keeps one', () {
      final inventory = Inventory()
        ..add(emberBlade)
        ..add(emberBlade);

      expect(inventory.weapons, [emberBlade]);
    });

    test('restore puts back the snapshot', () {
      final inventory = Inventory()..add(healthPotion);
      final atLevelStart = inventory.snapshot();

      inventory
        ..add(healthPotion)
        ..add(emberBlade)
        ..equip(emberBlade);
      inventory.restore(atLevelStart);

      expect(inventory.potions, 1);
      expect(inventory.weapons, isEmpty);
      expect(inventory.equippedWeapon, isNull);
    });

    test('notifies listeners on change', () {
      final inventory = Inventory();
      var calls = 0;
      inventory.addListener(() => calls++);

      inventory.add(healthPotion);
      inventory.add(emberBlade);
      inventory.equip(emberBlade);

      expect(calls, 3);
    });
  });

  group('InventoryPanel', () {
    testWidgets('uses a potion and equips a weapon', (tester) async {
      final inventory = Inventory()
        ..add(healthPotion)
        ..add(healthPotion)
        ..add(emberBlade);
      var life = 40.0;

      await tester.pumpWidget(
        MaterialApp(
          home: InventoryPanel(
            inventory: inventory,
            currentLife: () => life,
            maxLife: () => 100,
            attackDamage: () => 25 + inventory.damageBonus,
            onUsePotion: () {
              life += inventory.usePotion(currentLife: life, maxLife: 100);
            },
          ),
        ),
      );

      expect(find.text('Health Potion ×2'), findsOneWidget);
      expect(find.text('Empty slot'), findsOneWidget);
      expect(find.text('Attack damage: 25'), findsOneWidget);

      await tester.tap(find.text('USE'));
      await tester.pump();
      expect(find.text('Health Potion ×1'), findsOneWidget);
      expect(find.text('Health: 70/100'), findsOneWidget);

      await tester.tap(find.text('EQUIP'));
      await tester.pump();
      expect(find.text('Empty slot'), findsNothing);
      expect(find.text('UNEQUIP'), findsOneWidget);
      expect(find.text('Attack damage: 35'), findsOneWidget);
    });

    testWidgets('USE is disabled at full life', (tester) async {
      final inventory = Inventory()..add(healthPotion);

      await tester.pumpWidget(
        MaterialApp(
          home: InventoryPanel(
            inventory: inventory,
            currentLife: () => 100,
            maxLife: () => 100,
            attackDamage: () => 25,
            onUsePotion: () {},
          ),
        ),
      );

      final use = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'USE'),
      );
      expect(use.onPressed, isNull);
    });
  });
}
