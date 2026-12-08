import 'dart:ui';

import 'package:bonfire/bonfire.dart';

/// A ground slam, drawn on the floor: first the warning, a ring that marks
/// how far the slam will reach and fills from the middle as it comes, then
/// the burst as it lands.
///
/// It only draws. Whoever is slamming says how far along the warning is,
/// through [progress], calls [land] when the slam comes down, and deals the
/// damage. A warning that is called off is removed by them too.
class SlamEffect extends GameComponent {
  SlamEffect({
    required Vector2 centre,
    required this.radius,
    this.color = const Color(0xFFFF6A2B),
  }) {
    anchor = Anchor.center;
    // Room round the ring for the burst, which spreads past it.
    size = Vector2.all(radius * 2 * _burstSpread);
    position = centre;
  }

  /// How far from its middle the slam hits.
  final double radius;

  final Color color;

  /// How far through the warning the slam is, from 0 to 1.
  double progress = 0;

  /// How long the burst stays once the slam has landed, in seconds. Counted
  /// in game time, so it stops with the game.
  static const double burstTime = 0.35;

  /// How far past the ring the burst spreads, as a multiple of [radius].
  static const double _burstSpread = 1.2;

  /// Seconds since the slam landed, or null while it is still a warning.
  double? _sinceLanding;

  /// Whether the slam has come down.
  bool get hasLanded => _sinceLanding != null;

  final Paint _fill = Paint();
  final Paint _edge = Paint()..style = PaintingStyle.stroke;

  /// Ends the warning and plays the burst. The effect removes itself when
  /// the burst is over.
  void land() {
    _sinceLanding ??= 0;
  }

  /// On the floor: over the map and under everyone standing on it. Bonfire
  /// would otherwise sort it among the fighters by where its box ends.
  @override
  int get priority => LayerPriority.MAP + 1;

  @override
  void update(double dt) {
    super.update(dt);
    final since = _sinceLanding;
    if (since == null) return;
    _sinceLanding = since + dt;
    if (since + dt >= burstTime && !isRemoving) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final middle = Offset(size.x / 2, size.y / 2);
    final since = _sinceLanding;
    if (since == null) {
      _renderWarning(canvas, middle);
    } else {
      _renderBurst(canvas, middle, (since / burstTime).clamp(0.0, 1.0));
    }
  }

  void _renderWarning(Canvas canvas, Offset middle) {
    final along = progress.clamp(0.0, 1.0);
    // The whole of the ground that will be hit, from the first moment, so
    // the player can see how far they have to go.
    _fill.color = color.withValues(alpha: 0.12 + 0.08 * along);
    canvas.drawCircle(middle, radius, _fill);
    // What fills it: when this reaches the edge, the slam lands.
    _fill.color = color.withValues(alpha: 0.2 + 0.25 * along);
    canvas.drawCircle(middle, radius * along, _fill);
    _edge
      ..color = color.withValues(alpha: 0.6 + 0.4 * along)
      ..strokeWidth = 2;
    canvas.drawCircle(middle, radius, _edge);
  }

  void _renderBurst(Canvas canvas, Offset middle, double along) {
    final fade = 1 - along;
    _fill.color = const Color(0xFFFFE0B2).withValues(alpha: 0.55 * fade);
    canvas.drawCircle(middle, radius, _fill);
    _edge
      ..color = const Color(0xFFFFFFFF).withValues(alpha: fade)
      ..strokeWidth = 2 + 6 * fade;
    canvas.drawCircle(
      middle,
      radius * (1 + (_burstSpread - 1) * along),
      _edge,
    );
  }
}
