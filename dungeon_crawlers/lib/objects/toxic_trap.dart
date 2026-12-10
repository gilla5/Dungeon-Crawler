import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';

import '../maps/dungeon_tile.dart';

/// Toxic floor trap that activates only while stepped on.
class ToxicTrap extends GameDecoration with WithSensor<Player> {
  /// What the trap takes each time it strikes.
  static const double damage = 5;

  /// How often the trap strikes a player standing on it, in milliseconds.
  static const int hitInterval = 200;

  /// How long the trap shows it has gone off after the last strike, in
  /// seconds.
  static const double activeTime = 0.35;

  bool _showActiveSprite = false;
  double _activeTimer = 0.0;

  ToxicTrap({required super.position})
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
      _activeTimer = activeTime;
      if (!_showActiveSprite) {
        _showActiveSprite = true;
        _setActiveSprite();
      }
      player.life.handleAttack(AttackOriginEnum.WORLD, damage, 'toxic_trap');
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

  Future<void> _setSafeSprite() async {
    final safe = await MapAssetsManager.getFutureSprite(
      'night_vault/traps/toxic_green_frame_01.png',
    );
    sprite = safe;
  }

  Future<void> _setActiveSprite() async {
    final active = await MapAssetsManager.getFutureSprite(
      'night_vault/traps/toxic_green_frame_08.png',
    );
    sprite = active;
  }
}
