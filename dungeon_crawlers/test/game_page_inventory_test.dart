// The inventory and the weapon slot used as a player uses them: from the
// HUD's backpack button, in a running game, with what they change seen on
// the HUD and in the hero's own blows.

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/hud/attack_label.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  /// What the HUD's attack line says.
  String? attackShown(WidgetTester tester) {
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(AttackLabel),
        matching: find.byType(Text),
      ),
    );
    return text.data;
  }

  Future<void> openInventory(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Inventory'));
    await runFrames(tester, 20);
    expect(find.byType(InventoryPanel), findsOneWidget);
  }

  Future<void> closeInventory(WidgetTester tester) async {
    await tester.tap(find.text('CLOSE'));
    await runFrames(tester, 20);
    expect(find.byType(InventoryPanel), findsNothing);
  }

  /// Stands the hero on the first [item] lying in the level and runs the
  /// game until it has been picked up.
  Future<void> pickUp(
    WidgetTester tester,
    BonfireGame game,
    GameItem item,
  ) async {
    final pickup = game.query<ItemPickup>().firstWhere((p) => p.item == item);
    await placeHero(tester, game, pickup.rectCollision.center.toVector2());
    for (var i = 0; i < 60 && pickup.isMounted; i++) {
      await pumpFrames(tester);
    }
    expect(pickup.isMounted, isFalse, reason: '${item.name} was not taken');
    await pumpFrames(tester, 2);
  }

  testWidgets('the HUD shows the hero\'s attack from the start, and it goes '
      'up with a level gained', (tester) async {
    // 40 XP: a Vault Sentry's 18 is a level.
    final game = await pumpGamePage(
      tester,
      startingProgress: const ProgressSnapshot(xp: 40),
    );
    final hero = heroOf(game);

    // The Dark Knight: attack stat 5, so 25 a blow.
    expect(hero.attackDamage, 25);
    expect(attackShown(tester), 'ATK 25');
    expect(find.text('LV 1'), findsOneWidget);

    // A level from a kill of one of the level's own enemies adds 2 to a
    // blow, on the hero and on the HUD.
    enemiesOf(game)
        .firstWhere((enemy) => enemy.type == vaultSentry)
        .life
        .handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
    await pumpFrames(tester, 2);
    expect(find.text('LV 2'), findsOneWidget);
    expect(hero.attackDamage, 27);
    expect(attackShown(tester), 'ATK 27');
  });

  testWidgets('a potion picked up shows on the backpack, and USE in the '
      'inventory heals the hero and the HUD shows it', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    final badge = find.byType(Badge);
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);

    await pickUp(tester, game, healthPotion);
    expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
    expect(find.text('Picked up Health Potion'), findsOneWidget);

    hero.life.handleAttack(AttackOriginEnum.WORLD, 50, 'test');
    await pumpFrames(tester, 2);
    expect(find.text('50/100'), findsOneWidget);

    await openInventory(tester);
    expect(find.text('${healthPotion.name} ×1'), findsOneWidget);
    await tester.tap(find.text('USE'));
    await runFrames(tester, 5);

    // 30 back, one potion fewer, and USE is off with none left.
    expect(hero.life.value, 80);
    expect(find.text('${healthPotion.name} ×0'), findsOneWidget);
    expect(find.text('Health: 80/100'), findsOneWidget);
    final use = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('USE'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(use.onPressed, isNull);

    await closeInventory(tester);
    expect(find.text('80/100'), findsOneWidget);
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    expect(game.paused, isFalse, reason: 'closing the inventory resumes');
  });

  testWidgets('the Ember Blade picked up is carried, not equipped; EQUIP '
      'makes the hero\'s blows 10 harder and the HUD and the panel say so; '
      'UNEQUIP takes it back', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    await pickUp(tester, game, emberBlade);
    expect(hero.attackDamage, 25, reason: 'carried is not equipped');
    expect(attackShown(tester), 'ATK 25');

    await openInventory(tester);
    expect(find.text('Empty slot'), findsOneWidget);
    expect(find.text('Attack damage: 25'), findsOneWidget);

    await tester.tap(find.text('EQUIP'));
    await runFrames(tester, 5);
    expect(find.text('UNEQUIP'), findsOneWidget);
    expect(find.text('Empty slot'), findsNothing);
    expect(find.text('Attack damage: 35'), findsOneWidget);
    expect(hero.weaponDamageBonus, emberBlade.damageBonus);
    expect(hero.attackDamage, 35);
    await closeInventory(tester);
    expect(attackShown(tester), 'ATK 35');

    // A real blow lands for 35.
    final enemy = await addEnemy(
      tester,
      game,
      type: orcBrute,
      offset: Vector2(34, 0),
    );
    final before = enemy.life.value;
    hero.execAttack();
    for (var i = 0; i < 60 && enemy.life.value == before; i++) {
      await runFrames(tester, 1);
    }
    expect(before - enemy.life.value, 35);

    await openInventory(tester);
    await tester.tap(find.text('UNEQUIP'));
    await runFrames(tester, 5);
    expect(find.text('Empty slot'), findsOneWidget);
    expect(find.text('EQUIP'), findsOneWidget);
    expect(find.text('Attack damage: 25'), findsOneWidget);
    expect(hero.attackDamage, 25);
    await closeInventory(tester);
    expect(attackShown(tester), 'ATK 25');
  });
}
