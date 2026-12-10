import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Pins what the dungeon choice shows and where each card leads.
void main() {
  setUp(() => gameSaves = GameSaves(MemorySaveStore()));
  tearDown(() => gameSaves = GameSaves(MemorySaveStore()));

  Future<void> showMaps(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MapSelectionScreen()));
    await tester.pump();
  }

  Finder cardOf(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(Card));

  testWidgets('shows one card per dungeon, in order, with its words, colour '
      'and icon', (tester) async {
    await showMaps(tester);

    expect(find.text('CHOOSE YOUR DUNGEON'), findsOneWidget);
    expect(find.text('SELECT A DUNGEON'), findsOneWidget);
    expect(find.byType(Card), findsNWidgets(2));

    const expected = [
      (
        title: 'The Night Vault',
        subtitle: 'A silent vault of forgotten secrets',
        color: Color(0xFF167D7A),
        icon: Icons.nightlight_round,
      ),
      (
        title: 'The Molten Depths',
        subtitle: 'Lava, ash, and a dangerous descent',
        color: Color(0xFF9B401F),
        icon: Icons.local_fire_department_rounded,
      ),
    ];
    for (final level in expected) {
      final card = cardOf(level.title);
      expect(card, findsOneWidget, reason: level.title);
      expect(
        find.descendant(of: card, matching: find.text(level.subtitle)),
        findsOneWidget,
        reason: level.title,
      );
      final avatar = tester.widget<CircleAvatar>(
        find.descendant(of: card, matching: find.byType(CircleAvatar)),
      );
      expect(avatar.backgroundColor, level.color, reason: level.title);
      expect(
        find.descendant(of: card, matching: find.byIcon(level.icon)),
        findsOneWidget,
        reason: level.title,
      );
    }

    final first = tester.getRect(cardOf(expected[0].title));
    final second = tester.getRect(cardOf(expected[1].title));
    // A card's box takes in its margin, so this is the gap between them.
    expect(second.top - first.bottom, 18);
    expect(tester.takeException(), isNull);
  });

  for (final (index, title) in const [
    (0, 'The Night Vault'),
    (1, 'The Molten Depths'),
  ]) {
    testWidgets('$title leads to the hero choice for dungeon $index', (
      tester,
    ) async {
      await showMaps(tester);

      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      final selection = tester.widget<CharacterSelectionScreen>(
        find.byType(CharacterSelectionScreen),
      );
      expect(selection.levelIndex, index);
      expect(tester.takeException(), isNull);
    });
  }
}
