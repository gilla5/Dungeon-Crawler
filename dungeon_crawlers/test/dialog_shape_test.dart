import 'package:dungeon_crawlers/hud/pause_menu.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/inventory/inventory_panel.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

/// The frame of the game's dialogs: dark, rounded, with a line round it.
const _panel = Color(0xFF1C1510);

RoundedRectangleBorder _edgeOf(Color color) => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(8),
  side: BorderSide(color: color, width: 2),
);

void main() {
  tearDown(GameSettingsController.instance.resetToDefaults);

  void expectFrame(WidgetTester tester, Color edge) {
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, _panel);
    expect(dialog.shape, _edgeOf(edge));
  }

  testWidgets('the pause menu is framed in gold', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PauseMenu(onResume: () {}, onSettings: () {}, onQuit: () {}),
      ),
    );

    expectFrame(tester, const Color(0xFFE7D2A4));
  });

  testWidgets('the inventory is framed in gold', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: InventoryPanel(
          inventory: Inventory(),
          currentLife: () => 100,
          maxLife: () => 100,
          attackDamage: () => 25,
          onUsePotion: () {},
        ),
      ),
    );

    expectFrame(tester, const Color(0xFFE7D2A4));
  });

  testWidgets('YOU DIED is framed in red', (tester) async {
    final game = await pumpGamePage(tester);

    heroOf(game).onDeath!();
    await runFrames(tester, 20);

    expect(find.text('YOU DIED'), findsOneWidget);
    expectFrame(tester, const Color(0xFFD32F2F));
  });
}
