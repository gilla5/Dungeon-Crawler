import 'dart:math';
import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';

import '../maps/dungeon_tile.dart';

/// Floor vent that erupts on a timer and burns the player while erupting.
///
/// Each cycle is dormant, then a warning glow, then a flame burst. Only the
/// burst deals damage. Its map layer is handled by objectsBuilder, so the vent
/// draws the grate tile itself.
class VentHazard extends GameDecoration with WithSensor<Player> {
  static const double dormantTime = 1.6;
  static const double warningTime = 0.6;
  static const double eruptTime = 0.8;
  static const double cycleTime = dormantTime + warningTime + eruptTime;

  static const double damage = 10;
  static const double hitInterval = 0.4;

  /// How far the flame, and so the hit area, reaches above the grate.
  static const double flameReach = 12;

  VentHazard({required super.position})
      : phaseOffset = phaseOffsetFor(position),
        super(size: Vector2.all(dungeonTileSize));

  /// Where in the cycle this vent starts.
  final double phaseOffset;

  late double _time = phaseOffset;
  double _hitCooldown = 0;

  final Paint _glowPaint = Paint();
  final Paint _flamePaint = Paint();

  /// Vents sit in columns four tiles apart. Neighbouring columns start half a
  /// cycle apart, so the player crosses one and waits out the next.
  static double phaseOffsetFor(Vector2 position) {
    final tileX = (position.x / dungeonTileSize).round();
    return (tileX ~/ 4).isOdd ? cycleTime / 2 : 0;
  }

  double get _cycle => _time % cycleTime;
  bool get isWarning =>
      _cycle >= dormantTime && _cycle < dormantTime + warningTime;
  bool get isErupting => _cycle >= dormantTime + warningTime;

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    // Tile 59 of the Molten Depths spritesheet: column 3, row 7.
    sprite = await MapAssetsManager.getFutureSprite(
      'molten_depths/spritesheet.png',
      position: Vector2(3, 7),
      size: Vector2.all(dungeonTileSize),
    );

    add(
      RectangleHitbox(
        position: Vector2(0, -flameReach),
        size: Vector2(size.x, size.y + flameReach),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );

    sensor.setup(interval: 50);
    sensor.onContactListener((player) {
      if (!isErupting || _hitCooldown > 0) return;
      _hitCooldown = hitInterval;
      player.life.handleAttack(AttackOriginEnum.WORLD, damage, 'vent');
    });

    return super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (_hitCooldown > 0) _hitCooldown -= dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final cx = size.x / 2;
    final cy = size.y / 2;
    if (isWarning) {
      final k = (_cycle - dormantTime) / warningTime;
      _glowPaint.color = Color.fromRGBO(255, 120, 30, 0.25 + 0.5 * k);
      canvas.drawCircle(Offset(cx, cy), 5 + 3 * k, _glowPaint);
    } else if (isErupting) {
      final flicker = sin(_time * 40) * 1.5;
      _flamePaint.color = const Color(0xD9E8501A);
      canvas.drawOval(
        Rect.fromLTRB(cx - 8, -flameReach + flicker, cx + 8, cy + 7),
        _flamePaint,
      );
      _flamePaint.color = const Color(0xE6FFB43C);
      canvas.drawOval(
        Rect.fromLTRB(cx - 5, -6 - flicker, cx + 5, cy + 6),
        _flamePaint,
      );
      _flamePaint.color = const Color(0xF2FFF0B0);
      canvas.drawOval(
        Rect.fromLTRB(cx - 2.5, 2 + flicker, cx + 2.5, cy + 5),
        _flamePaint,
      );
    }
  }
}
