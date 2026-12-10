import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  testWidgets('changing camera zoom applies to the running game', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final zoomAtDefault = game.camera.zoom;

    settings.update(settings.value.copyWith(cameraZoom: 1.5));
    await runFrames(tester);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    expect(game.camera.zoom, closeTo(zoomAtDefault * 1.5, 0.0001));

    settings.update(settings.value.copyWith(cameraZoom: 1.0));
    await runFrames(tester);

    expect(game.camera.zoom, closeTo(zoomAtDefault, 0.0001));
  });

  // The camera shows 16 tiles of 24 px across the longer side of the
  // screen, times the zoom setting.
  double zoomFor(Size screen, {double setting = 1}) =>
      screen.longestSide / (24 * 16) * setting;

  testWidgets('resizing the window keeps 16 tiles across the longer side, '
      'without restarting the level', (tester) async {
    const small = Size(640, 300);
    const large = Size(1280, 720);
    tester.view.physicalSize = small;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final game = await pumpGamePage(tester);
    expect(game.camera.zoom, closeTo(zoomFor(small), 0.0001));

    tester.view.physicalSize = large;
    await runFrames(tester);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    expect(game.camera.zoom, closeTo(zoomFor(large), 0.0001));
  });

  testWidgets('a resize keeps the zoom setting', (tester) async {
    const small = Size(640, 300);
    const large = Size(1280, 720);
    tester.view.physicalSize = small;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    settings.update(settings.value.copyWith(cameraZoom: 1.5));
    final game = await pumpGamePage(tester);

    tester.view.physicalSize = large;
    await runFrames(tester);

    expect(game.camera.zoom, closeTo(zoomFor(large, setting: 1.5), 0.0001));
  });
}
