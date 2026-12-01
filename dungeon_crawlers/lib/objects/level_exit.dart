import 'dart:math';
import 'dart:ui';

import 'package:bonfire/bonfire.dart';

/// Level exit the player walks onto. Calls [onExit] once on first contact.
///
/// Its map layer is handled by objectsBuilder, so Bonfire does not draw the
/// layer's tiles; the exit draws itself as a dark doorway with a pulsing glow.
class LevelExit extends GameDecoration with WithSensor<Player> {
  LevelExit({required super.position, required this.onExit})
      : super(size: Vector2.all(24));

  final VoidCallback onExit;

  bool _used = false;
  double _time = 0;

  final Paint _doorPaint = Paint()..color = const Color(0xFF0B0806);
  final Paint _glowPaint = Paint();
  final Paint _framePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  @override
  Future<void> onLoad() async {
    sensor.onContactListener((player) {
      if (_used || player.isDead) return;
      _used = true;
      onExit();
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
    final pulse = 0.5 + 0.5 * sin(_time * 3);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect, _doorPaint);
    _glowPaint.color = Color.fromRGBO(255, 196, 80, 0.25 + 0.45 * pulse);
    canvas.drawRect(rect.deflate(4), _glowPaint);
    _framePaint.color = Color.fromRGBO(255, 214, 110, 0.6 + 0.4 * pulse);
    canvas.drawRect(rect.deflate(1), _framePaint);
  }
}
