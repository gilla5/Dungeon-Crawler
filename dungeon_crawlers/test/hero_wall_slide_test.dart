import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;
const _moltenDepths = 1;
const _tile = 24.0;

/// Holds [first] until the hero is against a wall, then adds [second] and
/// keeps both held, as a player does to slide along that wall.
Future<Rect> _pushThenSlide(
  WidgetTester tester, {
  required int level,
  required LogicalKeyboardKey first,
  required LogicalKeyboardKey second,
}) async {
  final game = await pumpGamePage(tester, levelIndex: level);
  final hero = heroOf(game);

  await tester.sendKeyDownEvent(first);
  await pumpFrames(tester, 90);
  await tester.sendKeyDownEvent(second);
  await pumpFrames(tester, 140);
  await tester.sendKeyUpEvent(second);
  await tester.sendKeyUpEvent(first);
  await pumpFrames(tester, 2);

  return hero.rectCollision;
}

void main() {
  // The Night Vault spawn room is columns 22-29 and rows 56-62, with walls
  // made of one collision box per tile. Its bottom corners are at row 63.
  const roomLeft = 22 * _tile;
  const roomRight = 30 * _tile;
  const roomBottom = 63 * _tile;

  testWidgets('sliding down the right wall carries on past the tile seams', (
    tester,
  ) async {
    final box = await _pushThenSlide(
      tester,
      level: _nightVault,
      first: LogicalKeyboardKey.keyD,
      second: LogicalKeyboardKey.keyS,
    );

    expect(box.right, closeTo(roomRight, 1));
    expect(box.bottom, closeTo(roomBottom, 1));
  });

  testWidgets('sliding down the left wall carries on past the tile seams', (
    tester,
  ) async {
    final box = await _pushThenSlide(
      tester,
      level: _nightVault,
      first: LogicalKeyboardKey.keyA,
      second: LogicalKeyboardKey.keyS,
    );

    expect(box.left, closeTo(roomLeft, 1));
    expect(box.bottom, closeTo(roomBottom, 1));
  });

  testWidgets('sliding along the bottom wall carries on past the tile seams', (
    tester,
  ) async {
    // Down the left wall into the bottom-left corner, then along the bottom
    // wall. The wall ends at column 24, where the floor steps down a row.
    final game = await pumpGamePage(tester, levelIndex: _nightVault);
    final hero = heroOf(game);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await pumpFrames(tester, 90);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    await pumpFrames(tester, 110);
    expect(hero.rectCollision.bottom, closeTo(roomBottom, 1));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    await pumpFrames(tester, 60);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);

    // Past the end of the wall the hero drops into the lower row.
    expect(hero.rectCollision.left, greaterThan(24 * _tile));
    expect(hero.rectCollision.bottom, greaterThan(roomBottom + 1));
  });

  testWidgets('sliding works in the Molten Depths as well', (tester) async {
    // The spawn room's left wall is column 41; a barrel stands in the
    // bottom-left corner, on row 75.
    final box = await _pushThenSlide(
      tester,
      level: _moltenDepths,
      first: LogicalKeyboardKey.keyA,
      second: LogicalKeyboardKey.keyS,
    );

    expect(box.left, closeTo(42 * _tile, 1));
    expect(box.bottom, closeTo(75 * _tile, 1));
  });
}
