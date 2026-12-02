import 'package:dungeon_crawlers/settings/game_settings.dart';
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
}
