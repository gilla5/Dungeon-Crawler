import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    HeroProgress? progress,
    Inventory? inventory,
  }) async {
    final carried = inventory ?? Inventory();
    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPanel(
          inventory: carried,
          currentLife: () => 80,
          maxLife: () => progress?.maxLife ?? 100,
          attackDamage: () =>
              25 + carried.damageBonus + (progress?.damageBonus ?? 0),
          onUsePotion: () {},
          progress: progress,
        ),
      ),
    );
  }

  group('the inventory panel', () {
    testWidgets('shows a new hero as level 1 with nothing towards level 2', (
      tester,
    ) async {
      await pumpPanel(tester, progress: HeroProgress());

      expect(find.text('HERO'), findsOneWidget);
      expect(find.text('Level 1'), findsOneWidget);
      expect(find.text('XP: 0 of 50 to level 2'), findsOneWidget);
      expect(find.text('Attack damage: 25'), findsOneWidget);
      expect(find.text('Health: 80/100'), findsOneWidget);
    });

    testWidgets('shows the level, the experience towards the next, and the '
        'life and damage that level gives', (tester) async {
      await pumpPanel(
        tester,
        progress: HeroProgress(level: 4, xp: 125),
        inventory: Inventory()
          ..add(emberBlade)
          ..equip(emberBlade),
      );

      expect(find.text('Level 4'), findsOneWidget);
      expect(find.text('XP: 125 of 200 to level 5'), findsOneWidget);
      expect(find.text('Attack damage: 41'), findsOneWidget);
      expect(find.text('Health: 80/130'), findsOneWidget);
    });

    testWidgets('says MAX at the highest level', (tester) async {
      await pumpPanel(
        tester,
        progress: HeroProgress(level: HeroProgress.maxLevel),
      );

      expect(find.text('Level 8'), findsOneWidget);
      expect(find.text('XP: MAX'), findsOneWidget);
      expect(find.textContaining('to level'), findsNothing);
    });

    testWidgets('follows the progress if it changes while the panel is '
        'open', (tester) async {
      final progress = HeroProgress()..gainXp(40);
      await pumpPanel(tester, progress: progress);
      expect(find.text('XP: 40 of 50 to level 2'), findsOneWidget);

      progress.gainXp(18);
      await tester.pump();

      expect(find.text('Level 2'), findsOneWidget);
      expect(find.text('XP: 8 of 100 to level 3'), findsOneWidget);
      expect(find.text('Attack damage: 27'), findsOneWidget);
      expect(find.text('Health: 80/110'), findsOneWidget);
    });

    testWidgets('never writes experience the way life is written', (
      tester,
    ) async {
      await pumpPanel(tester, progress: HeroProgress(level: 2, xp: 80));

      final counts = RegExp(r'^\d+/\d+$');
      expect(
        tester
            .widgetList<Text>(find.byType(Text))
            .where((text) => counts.hasMatch(text.data ?? '')),
        isEmpty,
      );
      expect(find.text('XP: 80 of 100 to level 3'), findsOneWidget);
    });

    testWidgets('given no progress shows what it always did, and nothing '
        'about levels', (tester) async {
      await pumpPanel(tester);

      expect(find.text('HERO'), findsNothing);
      expect(find.textContaining('Level'), findsNothing);
      expect(find.textContaining('XP'), findsNothing);
      expect(find.text('WEAPON'), findsOneWidget);
      expect(find.text('ITEMS'), findsOneWidget);
      expect(find.text('Attack damage: 25'), findsOneWidget);
      expect(find.text('Health: 80/100'), findsOneWidget);
    });
  });
}
