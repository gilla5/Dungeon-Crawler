import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Pins what the character gallery shows, as it is, before it is moved out
// of main.dart.
void main() {
  tearDown(() {
    GameSettingsController.instance.resetToDefaults();
    gameSaves = GameSaves(MemorySaveStore());
  });

  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Lets a page change finish. Not pumpAndSettle: the start screen under
  /// the gallery is never still.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openGallery(WidgetTester tester) async {
    gameSaves = GameSaves(MemorySaveStore());
    await tester.pumpWidget(const MyApp());
    await settle(tester);
    await tester.tap(find.text('CHARACTERS'));
    await settle(tester);
  }

  /// How many of the five segments of [character]'s card are lit in
  /// [color]: the stat that colour stands for.
  int litSegments(
    WidgetTester tester,
    PlayableCharacter character,
    Color color,
  ) {
    final card = find.ancestor(
      of: find.text(character.name.toUpperCase()),
      matching: find.byType(Card),
    );
    return tester
        .widgetList<Container>(
          find.descendant(of: card, matching: find.byType(Container)),
        )
        .where((c) {
          final decoration = c.decoration;
          return decoration is BoxDecoration && decoration.color == color;
        })
        .length;
  }

  testWidgets('CHARACTERS opens the gallery: a card for every hero, with '
      'their description and stats', (tester) async {
    // Tall enough for every card to be built at once.
    useScreen(tester, const Size(400, 1600));
    await openGallery(tester);

    expect(find.text('CHARACTER GALLERY'), findsOneWidget);
    expect(find.text('MEET THE CRAWLERS'), findsOneWidget);
    expect(
      find.text('Explore stats and combat styles for each fighter.'),
      findsOneWidget,
    );
    expect(find.byType(Card), findsNWidgets(playableCharacters.length));
    expect(find.text('ATK'), findsNWidgets(playableCharacters.length));
    expect(find.text('SPD'), findsNWidgets(playableCharacters.length));
    expect(find.text('DEF'), findsNWidgets(playableCharacters.length));

    for (final character in playableCharacters) {
      expect(find.text(character.name.toUpperCase()), findsOneWidget);
      expect(find.text(character.description), findsOneWidget);
      expect(
        litSegments(tester, character, Colors.redAccent),
        character.attackStat,
        reason: '${character.name} ATK',
      );
      expect(
        litSegments(tester, character, Colors.lightBlueAccent),
        character.speedStat,
        reason: '${character.name} SPD',
      );
      expect(
        litSegments(tester, character, Colors.lightGreenAccent),
        character.defenseStat,
        reason: '${character.name} DEF',
      );
    }
    expect(tester.takeException(), isNull);
  });

  for (final screen in const [Size(360, 640), Size(640, 360)]) {
    testWidgets('fits a ${screen.width.toInt()}x${screen.height.toInt()} '
        'screen, scrolled to the last hero', (tester) async {
      useScreen(tester, screen);
      await openGallery(tester);

      await tester.scrollUntilVisible(
        find.text(playableCharacters.last.name.toUpperCase()),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('back returns to the start screen', (tester) async {
    await openGallery(tester);

    await tester.pageBack();
    await settle(tester);

    expect(find.text('CHARACTER GALLERY'), findsNothing);
    expect(find.text('PLAY'), findsOneWidget);
  });
}
