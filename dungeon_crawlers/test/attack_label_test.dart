import 'package:dungeon_crawlers/hud/attack_label.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, AttackLabel label) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: label)),
      ),
    );
  }

  group('AttackLabel', () {
    test('is 5 per point of the attack stat for a new hero', () {
      final label = AttackLabel(
        attackStat: 5,
        inventory: Inventory(),
        progress: HeroProgress(),
      );
      expect(label.text, 'ATK 25');
    });

    test(
      'adds the equipped weapon and the level, as the hero\'s blow does',
      () {
        final inventory = Inventory()..add(emberBlade);
        final progress = HeroProgress(level: 3);
        final label = AttackLabel(
          attackStat: 4,
          inventory: inventory,
          progress: progress,
        );
        // 20 for the stat, 4 for level 3, nothing for a blade only carried.
        expect(label.text, 'ATK 24');

        inventory.equip(emberBlade);
        expect(label.text, 'ATK 34');

        inventory.unequip();
        expect(label.text, 'ATK 24');
      },
    );

    testWidgets('redraws when a weapon is equipped or unequipped and when a '
        'level is gained', (tester) async {
      final inventory = Inventory()..add(emberBlade);
      final progress = HeroProgress();
      await show(
        tester,
        AttackLabel(attackStat: 5, inventory: inventory, progress: progress),
      );
      expect(find.text('ATK 25'), findsOneWidget);

      inventory.equip(emberBlade);
      await tester.pump();
      expect(find.text('ATK 35'), findsOneWidget);

      progress.gainXp(HeroProgress.xpToNext(1));
      await tester.pump();
      expect(find.text('ATK 37'), findsOneWidget);

      inventory.unequip();
      await tester.pump();
      expect(find.text('ATK 27'), findsOneWidget);
    });
  });
}
