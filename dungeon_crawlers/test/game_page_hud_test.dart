import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  /// The heart on the health panel.
  Color heartColour(WidgetTester tester) {
    return tester.widget<Icon>(find.byIcon(Icons.favorite_rounded)).color!;
  }

  /// The fill of the health bar: the one bar on the HUD with no label read
  /// out, the XP bar and the boss's being labelled.
  Color barColour(WidgetTester tester) {
    final bar = tester.widget<LinearProgressIndicator>(
      find.byWidgetPredicate(
        (w) => w is LinearProgressIndicator && w.semanticsLabel == null,
      ),
    );
    return (bar.valueColor! as AlwaysStoppedAnimation<Color>).value;
  }

  group('the health panel', () {
    testWidgets('is the usual red above 30 life', (tester) async {
      final game = await pumpGamePage(tester);

      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 69, 'test');
      await pumpFrames(tester, 2);

      expect(find.text('31/100'), findsOneWidget);
      expect(heartColour(tester), const Color(0xFFE53935));
      expect(barColour(tester), const Color(0xFFE53935));
    });

    testWidgets('turns brighter red at 30 life and below', (tester) async {
      final game = await pumpGamePage(tester);

      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 70, 'test');
      await pumpFrames(tester, 2);

      expect(find.text('30/100'), findsOneWidget);
      expect(heartColour(tester), Colors.redAccent);
      expect(barColour(tester), Colors.red);
    });
  });

  group('the brightness setting darkens the game', () {
    /// The darkening over the game: inside the filter of the look.
    ColorFilter darkeningOf(WidgetTester tester) {
      return tester
          .widgetList<ColorFiltered>(find.byType(ColorFiltered))
          .elementAt(1)
          .colorFilter;
    }

    ColorFilter blackAt(double alpha) => ColorFilter.mode(
      Colors.black.withValues(alpha: alpha),
      BlendMode.darken,
    );

    for (final (brightness, alpha) in const [
      (1.0, 0.0),
      (0.5, 0.5),
      // Never more than 0.88: the dimmest setting is still a game.
      (0.1, 0.88),
    ]) {
      testWidgets('by $alpha at brightness $brightness', (tester) async {
        settings.update(settings.value.copyWith(brightness: brightness));
        await pumpGamePage(tester);

        expect(darkeningOf(tester), blackAt(alpha));
      });
    }

    testWidgets('and a change while playing reaches it at once', (
      tester,
    ) async {
      settings.update(settings.value.copyWith(brightness: 1.0));
      final game = await pumpGamePage(tester);

      settings.update(settings.value.copyWith(brightness: 0.5));
      await pumpFrames(tester, 2);

      expect(darkeningOf(tester), blackAt(0.5));
      expect(currentGame(tester), same(game));
    });
  });

  testWidgets('the hints pill follows the setting, and names the controls '
      'that are on screen', (tester) async {
    settings.update(
      settings.value.copyWith(showHints: true, showVirtualJoystick: false),
    );
    await pumpGamePage(tester);
    expect(find.byIcon(Icons.lightbulb_outline_rounded), findsOneWidget);
    expect(find.textContaining('WASD'), findsOneWidget);

    settings.update(settings.value.copyWith(showVirtualJoystick: true));
    await pumpFrames(tester, 2);
    expect(find.textContaining('Joystick to move'), findsOneWidget);

    settings.update(settings.value.copyWith(showHints: false));
    await pumpFrames(tester, 2);
    expect(find.byIcon(Icons.lightbulb_outline_rounded), findsNothing);
  });
}
