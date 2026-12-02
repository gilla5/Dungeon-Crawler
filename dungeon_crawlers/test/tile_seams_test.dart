import 'dart:ui';

import 'package:dungeon_crawlers/player/tile_seams.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Two wall tiles side by side, forming a floor edge along y = 100.
  const leftTile = Rect.fromLTWH(0, 100, 24, 24);
  const rightTile = Rect.fromLTWH(24, 100, 24, 24);
  const wall = [leftTile, rightTile];

  // Standing on the left tile, sunk 1 px into the wall and 1 px over the
  // seam, as when sliding right while pressing down.
  const heroOverSeam = Rect.fromLTWH(1, 77, 24, 24);

  test('a corner clipped at the seam between two wall tiles is a seam', () {
    // The right tile is touched only on the side that faces the left tile,
    // which nothing can reach.
    expect(touchesOnlySeam(heroOverSeam, rightTile, wall), isTrue);
  });

  test('the tile the hero is standing on is not a seam', () {
    expect(touchesOnlySeam(heroOverSeam, leftTile, wall), isFalse);
  });

  test('the corner of a tile that stands alone is not a seam', () {
    expect(touchesOnlySeam(heroOverSeam, rightTile, [rightTile]), isFalse);
  });

  test('a hairline gap between the tiles does not hide the seam', () {
    // Bonfire draws every other tile 0.48 px early, which leaves the wall
    // with gaps that size.
    const shiftedLeft = Rect.fromLTWH(-0.48, 100, 24, 24);

    expect(
      touchesOnlySeam(heroOverSeam, rightTile, [shiftedLeft, rightTile]),
      isTrue,
    );
  });

  test('the open corner of a step is not a seam', () {
    // A tile sitting on top of the right tile makes a step up. The hero has
    // clipped its top-left corner, which is open on both sides.
    const step = Rect.fromLTWH(24, 76, 24, 24);
    const hero = Rect.fromLTWH(1, 53, 24, 24);

    expect(touchesOnlySeam(hero, step, [...wall, step]), isFalse);
  });

  test('walking into the side of a step is not a seam', () {
    const step = Rect.fromLTWH(24, 76, 24, 24);
    const hero = Rect.fromLTWH(1, 75.9, 24, 24);

    expect(touchesOnlySeam(hero, step, [...wall, step]), isFalse);
  });

  test('a seam in a wall beside the hero is found as well', () {
    // Two tiles stacked into a wall whose face is x = 100. The hero is sunk
    // 1 px into the upper one and 1 px past the seam below it.
    const upper = Rect.fromLTWH(100, 0, 24, 24);
    const lower = Rect.fromLTWH(100, 24, 24, 24);
    const hero = Rect.fromLTWH(77, 1, 24, 24);

    expect(touchesOnlySeam(hero, lower, [upper, lower]), isTrue);
    expect(touchesOnlySeam(hero, upper, [upper, lower]), isFalse);
  });

  test('the inside corner of a room is handled by its two walls', () {
    // Floor along y = 100 and a wall whose face is x = 48, meeting at a
    // corner tile. The hero has moved diagonally into the corner.
    const floorTile = Rect.fromLTWH(24, 100, 24, 24);
    const cornerTile = Rect.fromLTWH(48, 100, 24, 24);
    const wallTile = Rect.fromLTWH(48, 76, 24, 24);
    const hero = Rect.fromLTWH(25, 77, 24, 24);
    const room = [floorTile, cornerTile, wallTile];

    expect(touchesOnlySeam(hero, cornerTile, room), isTrue);
    expect(touchesOnlySeam(hero, floorTile, room), isFalse);
    expect(touchesOnlySeam(hero, wallTile, room), isFalse);
  });

  test('tiles that are not touched are never a seam', () {
    const hero = Rect.fromLTWH(1, 50, 24, 24);

    expect(touchesOnlySeam(hero, rightTile, wall), isFalse);
  });
}
