import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/objects/spike_trap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('both spike trap frames lie inside the sprite sheet', (
    tester,
  ) async {
    final safe = await tester.runAsync(SpikeTrap.loadSafeSprite);
    final raised = await tester.runAsync(SpikeTrap.loadRaisedSprite);

    for (final sprite in [safe!, raised!]) {
      expect(
        sprite.srcPosition.x + sprite.srcSize.x,
        lessThanOrEqualTo(sprite.image.width),
        reason: 'a frame outside the sheet draws nothing',
      );
    }
    // The sheet is four 24 px frames in a row: flat first, raised last.
    expect(safe.srcPosition, Vector2(0, 0));
    expect(raised.srcPosition, Vector2(72, 0));
  });
}
