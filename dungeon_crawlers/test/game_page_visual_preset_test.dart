import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

/// The colour filter each look puts over the game, as the page has it.
const _filters = {
  'Normal': ColorFilter.mode(Colors.transparent, BlendMode.dst),
  'Moody Dark': ColorFilter.mode(Color(0x551B1B3A), BlendMode.darken),
  'Sepia Vintage': ColorFilter.mode(Color(0x55704214), BlendMode.color),
  'High Contrast': ColorFilter.mode(Color(0x22FFFFFF), BlendMode.overlay),
};

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  /// The filter over the whole game: the outermost on the page.
  ColorFilter lookOf(WidgetTester tester) {
    return tester
        .widgetList<ColorFiltered>(find.byType(ColorFiltered))
        .first
        .colorFilter;
  }

  for (final entry in _filters.entries) {
    testWidgets('the ${entry.key} look puts its filter over the game', (
      tester,
    ) async {
      settings.update(settings.value.copyWith(visualPreset: entry.key));
      await pumpGamePage(tester);

      expect(lookOf(tester), entry.value);
    });
  }

  testWidgets('a look chosen while playing reaches the game at once, '
      'without restarting the level', (tester) async {
    final game = await pumpGamePage(tester);
    expect(lookOf(tester), _filters['Normal']);

    settings.update(settings.value.copyWith(visualPreset: 'Sepia Vintage'));
    await pumpFrames(tester, 2);

    expect(lookOf(tester), _filters['Sepia Vintage']);
    expect(currentGame(tester), same(game));
  });

  testWidgets('a look the game does not know is Normal', (tester) async {
    settings.update(settings.value.copyWith(visualPreset: 'Neon'));
    await pumpGamePage(tester);

    expect(lookOf(tester), _filters['Normal']);
  });
}
