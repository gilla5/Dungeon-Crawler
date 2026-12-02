import 'dart:ui';

/// Walls are built from one square collision box per map tile, and Bonfire
/// pushes a moving body out of each box on its own, along whichever axis the
/// two overlap least.
///
/// That goes wrong where two wall tiles meet. A body sliding along a wall
/// while pressing into it clips the corner of the next tile by the same small
/// amount on both axes, so Bonfire may push it back the way it came instead
/// of out of the wall. It does that again every frame, and the body stays
/// stuck at the seam until the player lets go.
///
/// Returns true when [body] has only clipped a corner of [tile] across such a
/// seam: the side of [tile] it would be pushed out through is covered by one
/// of [solids], so nothing can really have come in through it. That contact
/// should be left alone; the covering tile pushes [body] out of both.
///
/// [solids] are the collision boxes of the wall tiles around [tile]. It is
/// read only when [body] has clipped a corner, so it may be an expensive
/// lazy iterable. It may include [tile] itself.
bool touchesOnlySeam(Rect body, Rect tile, Iterable<Rect> solids) {
  final overlap = body.intersect(tile);
  if (overlap.width <= 0 || overlap.height <= 0) return false;

  // Crossing a seam clips only as far as the body moved in one frame. A
  // deeper overlap on either axis is a plain collision.
  final clip = body.shortestSide / 4;
  if (overlap.width > clip || overlap.height > clip) return false;

  // Bonfire pushes along the axis of least overlap. When the two are this
  // close, either may be chosen.
  const tie = 0.01;
  final mayPushSideways = overlap.width <= overlap.height + tie;
  final mayPushVertically = overlap.height <= overlap.width + tie;

  // A point outside the side of the tile that faces the body, where the next
  // tile of a wall would be. Bonfire nudges some tiles by a fraction of a
  // pixel, so the point is well clear of the edge.
  final outside = tile.shortestSide / 2;
  if (mayPushSideways) {
    final x = body.center.dx < tile.center.dx
        ? tile.left - outside
        : tile.right + outside;
    if (_anyContains(solids, Offset(x, overlap.center.dy))) return true;
  }
  if (mayPushVertically) {
    final y = body.center.dy < tile.center.dy
        ? tile.top - outside
        : tile.bottom + outside;
    if (_anyContains(solids, Offset(overlap.center.dx, y))) return true;
  }
  return false;
}

bool _anyContains(Iterable<Rect> rects, Offset point) {
  for (final rect in rects) {
    if (rect.contains(point)) return true;
  }
  return false;
}
