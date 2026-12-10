import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';

import '../maps/dungeon_tile.dart';

/// Floor trap component that activates only while stepped on.
class SpikeTrap extends GameDecoration with WithSensor<Player> {
  /// What the trap takes each time it strikes.
  static const double damage = 5;

  /// How often the trap strikes a player standing on it, in milliseconds.
  static const int hitInterval = 200;

  /// How long the spikes stay up after the last strike, in seconds.
  static const double raisedTime = 0.35;

  bool _showActiveSprite = false;
  double _activeTimer = 0.0;

  SpikeTrap({required super.position})
    : super(size: Vector2.all(dungeonTileSize));

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    await _setSafeSprite();

    // Bonfire draws a decoration a little larger than asked, to hide the
    // seams between tiles. The sensor gets the tile itself, so a hero on one
    // trap is not also struck by the traps beside it.
    add(
      RectangleHitbox(
        position: (size - Vector2.all(dungeonTileSize)) / 2,
        size: Vector2.all(dungeonTileSize),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
    sensor.setup(interval: hitInterval);
    sensor.onContactListener((player) {
      _activeTimer = raisedTime;
      if (!_showActiveSprite) {
        _showActiveSprite = true;
        _setActiveSprite();
      }
      player.life.handleAttack(AttackOriginEnum.WORLD, damage, 'trap');
    });

    return super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_showActiveSprite) {
      _activeTimer -= dt;
      if (_activeTimer <= 0) {
        _showActiveSprite = false;
        _setSafeSprite();
      }
    }
  }

  static const _sheet = 'night_vault/traps/Trap-Spikes-Floor.png';

  /// The flat frame, shown while nobody stands on the trap.
  static Future<Sprite> loadSafeSprite() {
    return MapAssetsManager.getFutureSprite(
      _sheet,
      position: Vector2(0, 0),
      size: Vector2.all(dungeonTileSize),
    );
  }

  /// The raised-spikes frame, shown while the trap is stepped on.
  ///
  /// `position` is a frame index, not pixels: Bonfire multiplies it by `size`.
  static Future<Sprite> loadRaisedSprite() {
    return MapAssetsManager.getFutureSprite(
      _sheet,
      position: Vector2(3, 0),
      size: Vector2.all(dungeonTileSize),
    );
  }

  Future<void> _setSafeSprite() async {
    sprite = await loadSafeSprite();
  }

  Future<void> _setActiveSprite() async {
    sprite = await loadRaisedSprite();
  }
}
