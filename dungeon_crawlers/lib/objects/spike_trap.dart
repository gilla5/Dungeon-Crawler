import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';

import '../maps/dungeon_tile.dart';

/// Floor trap component that activates only while stepped on.
class SpikeTrap extends GameDecoration with WithSensor<Player> {
  bool _showActiveSprite = false;
  double _activeTimer = 0.0;

  SpikeTrap({required super.position})
      : super(
          size: Vector2.all(dungeonTileSize),
        );

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    await _setSafeSprite();

    sensor.setup(interval: 200);
    sensor.onContactListener((player) {
      _activeTimer = 0.35;
      if (!_showActiveSprite) {
        _showActiveSprite = true;
        _setActiveSprite();
      }
      player.life.handleAttack(AttackOriginEnum.WORLD, 5, 'trap');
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
