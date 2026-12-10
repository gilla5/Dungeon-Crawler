import 'dart:math';
import 'dart:ui';

import 'package:bonfire/bonfire.dart';

import '../audio/game_audio.dart';
import '../inventory/inventory.dart';
import '../maps/dungeon_tile.dart';

/// An item lying on the floor. Walking onto it calls [onPickup] once and
/// removes it.
///
/// Its map layer is handled by objectsBuilder, so Bonfire does not draw the
/// layer's tiles; the pickup draws itself as a flask or a sword.
class ItemPickup extends GameDecoration with WithSensor<Player> {
  ItemPickup({
    required super.position,
    required this.item,
    required this.onPickup,
  }) : super(size: Vector2.all(dungeonTileSize));

  final GameItem item;
  final void Function(GameItem item) onPickup;

  bool _taken = false;
  double _time = 0;

  final Paint _paint = Paint();

  @override
  Future<void> onLoad() async {
    sensor.onContactListener((player) {
      if (_taken || player.isDead) return;
      _taken = true;
      gameSounds.play(Sfx.pickup);
      onPickup(item);
      removeFromParent();
    });
    return super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final cx = size.x / 2;
    final cy = size.y / 2;
    final pulse = 0.5 + 0.5 * sin(_time * 3);

    _paint.color = Color.fromRGBO(255, 214, 110, 0.15 + 0.2 * pulse);
    canvas.drawCircle(Offset(cx, cy), 10, _paint);

    canvas.save();
    canvas.translate(cx - 12, cy - 12 + sin(_time * 3) * 1.5);
    if (item.kind == ItemKind.potion) {
      _drawFlask(canvas);
    } else {
      _drawSword(canvas);
    }
    canvas.restore();
  }

  // Both drawings use a 24x24 box.
  void _drawFlask(Canvas canvas) {
    _paint.color = const Color(0xFF8D6E63); // cork
    canvas.drawRect(const Rect.fromLTRB(9.5, 3.5, 14.5, 6), _paint);
    _paint.color = const Color(0xFFCFD8DC); // glass neck
    canvas.drawRect(const Rect.fromLTRB(10, 6, 14, 11), _paint);
    _paint.color = const Color(0xFFD32F2F); // potion
    canvas.drawCircle(const Offset(12, 15), 6, _paint);
    _paint.color = const Color(0xFFFF8A80); // highlight
    canvas.drawCircle(const Offset(10, 13), 1.5, _paint);
  }

  void _drawSword(Canvas canvas) {
    _paint.color = const Color(0xFFFFB43C); // ember blade
    canvas.drawRect(const Rect.fromLTRB(11, 2, 13, 15), _paint);
    _paint.color = const Color(0xFFFFF0B0); // blade edge
    canvas.drawRect(const Rect.fromLTRB(11.5, 2, 12.5, 15), _paint);
    _paint.color = const Color(0xFFE7D2A4); // guard
    canvas.drawRect(const Rect.fromLTRB(7, 15, 17, 17), _paint);
    _paint.color = const Color(0xFF6D4C41); // grip
    canvas.drawRect(const Rect.fromLTRB(11, 17, 13, 21), _paint);
    _paint.color = const Color(0xFFE7D2A4); // pommel
    canvas.drawCircle(const Offset(12, 22), 1.5, _paint);
  }
}
