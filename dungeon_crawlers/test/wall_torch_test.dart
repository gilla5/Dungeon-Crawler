import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  testWidgets('the hero can stand at the foot of the wall under a torch', (
    tester,
  ) async {
    // Molten Depths spawn room: the wall face is row 68, with a torch in its
    // left corner at column 42. The wall above it starts at row 67.
    const moltenDepths = 1;
    const wallFaceTop = 68 * 24.0;
    final game = await pumpGamePage(tester, levelIndex: moltenDepths);
    final hero = heroOf(game);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await pumpFrames(tester, 90);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await pumpFrames(tester, 120);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);

    expect(hero.rectCollision.left, closeTo(42 * 24, 1));
    expect(hero.rectCollision.top, closeTo(wallFaceTop, 1));
  });
}
