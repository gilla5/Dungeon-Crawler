import 'package:dungeon_crawlers/hud/fps_counter.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  testWidgets('FpsCounter reports the measured frame rate', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: FpsCounter()));
    expect(find.text('-- FPS'), findsOneWidget);

    // 20 ms a frame is 50 frames a second.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.text('50 FPS'), findsOneWidget);
  });

  testWidgets('the FPS setting shows a counter and no debug drawing', (
    tester,
  ) async {
    settings.update(settings.value.copyWith(showFps: true));
    final game = await pumpGamePage(tester);

    expect(find.byType(FpsCounter), findsOneWidget);
    expect(game.debugMode, isFalse);
  });

  testWidgets('the FPS setting can be switched during a level', (tester) async {
    final game = await pumpGamePage(tester);
    expect(find.byType(FpsCounter), findsNothing);

    settings.update(settings.value.copyWith(showFps: true));
    await runFrames(tester);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    expect(find.byType(FpsCounter), findsOneWidget);

    settings.update(settings.value.copyWith(showFps: false));
    await runFrames(tester);

    expect(find.byType(FpsCounter), findsNothing);
  });
}
