import 'dart:math';
import 'dart:ui';

import 'package:bonfire/bonfire.dart';

/// The arc of a blow, drawn in the world for a moment and then gone. It is
/// how a fighter with no attack art shows a swing: the four characters drawn
/// from idle-and-walk sheets, as heroes and as enemies.
///
/// It only draws. Damage is dealt by whoever swung.
class SlashEffect extends GameComponent {
  SlashEffect({
    required this.fighter,
    required this.direction,
    required this.offset,
    this.reach = 24,
    this.color = const Color(0xFFFFF0B0),
  }) {
    anchor = Anchor.center;
    size = Vector2.all(reach * 2);
    _follow();
    // Drawn over the fighters, as Bonfire draws its own attack effects.
    renderAboveComponents = true;
  }

  /// Whose blow this is. The arc stays in front of it if it walks on.
  final GameComponent fighter;

  /// Which way the blow goes, as an angle in radians: 0 is right, a quarter
  /// turn is down.
  final double direction;

  /// How far in that direction, from the middle of the fighter's body, the
  /// middle of the arc's circle is.
  final double offset;

  /// The radius of the arc.
  final double reach;

  final Color color;

  /// How long the arc stays, in seconds. Counted in game time, so it stops
  /// with the game.
  static const double duration = 0.16;

  /// Half the width of the arc, in radians.
  static const double _halfSweep = pi / 3;

  double _time = 0;

  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  void _follow() {
    position =
        fighter.rectCollision.center.toVector2() +
        Vector2(cos(direction), sin(direction)) * offset;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _follow();
    _time += dt;
    if (_time >= duration && !isRemoving) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final progress = (_time / duration).clamp(0.0, 1.0);
    final arc = Rect.fromCircle(
      center: Offset(size.x / 2, size.y / 2),
      radius: reach * (0.75 + 0.25 * progress),
    );
    // The blade sweeps across the arc, leaving a trail that fades.
    final swept = 2 * _halfSweep * (0.3 + 0.7 * progress);
    _paint
      ..color = color.withValues(alpha: 0.9 * (1 - progress))
      ..strokeWidth = 4 * (1 - 0.5 * progress);
    canvas.drawArc(arc, direction - _halfSweep, swept, false, _paint);
  }
}
