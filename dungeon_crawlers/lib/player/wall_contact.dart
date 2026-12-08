import 'package:bonfire/bonfire.dart';

import 'tile_seams.dart';

/// Decides whether touching [other] stops [body]. Everything solid does,
/// except a wall tile touched only across the seam it shares with the tile
/// next to it: see [touchesOnlySeam].
///
/// The hero and the enemies both ask this from their
/// `collision.onBlockMovementListener`, because anything that slides along
/// a wall jams on its seams without it.
bool solidContact(GameComponent body, GameComponent other) {
  if (other is! TileWithCollision) return true;
  final wallTiles = body.gameRef
      .collisions()
      .where((hitbox) => hitbox.parent is TileWithCollision)
      .map((hitbox) => hitbox.toAbsoluteRect());
  return !touchesOnlySeam(body.rectCollision, other.rectCollision, wallTiles);
}
