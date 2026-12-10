import 'dart:math';
import 'dart:ui';

import 'package:bonfire/bonfire.dart';

import '../maps/dungeon_tile.dart';

/// Level exit the player walks onto. Calls [onExit] once on first contact.
///
/// An exit can be locked: while [isLocked] says so, walking onto it does
/// not leave the level. It calls [onLocked] instead, so the player can be
/// told why, and it is drawn barred. The lock is only on the walking: a
/// direct call of [onExit] is not held back.
///
/// Its map layer is handled by objectsBuilder, so Bonfire does not draw the
/// layer's tiles; the exit draws itself as a dark doorway with a pulsing glow.
class LevelExit extends GameDecoration with WithSensor<Player> {
  LevelExit({
    required super.position,
    required this.onExit,
    this.isLocked,
    this.onLocked,
  }) : super(size: Vector2.all(dungeonTileSize));

  final VoidCallback onExit;

  /// Asked each time the player touches the exit, and each time it is
  /// drawn. An exit without it is never locked.
  final bool Function()? isLocked;

  /// Called when the player walks onto the exit while it is locked, and
  /// again every [lockedNoticeInterval] for as long as they stand on it.
  final VoidCallback? onLocked;

  /// Seconds between two calls of [onLocked]. The sensor reports a player
  /// standing on the exit ten times a second.
  static const double lockedNoticeInterval = 3;

  /// How long the flash of a lock coming off lasts, in seconds.
  static const double unlockFlashTime = 0.8;

  bool _used = false;
  double _time = 0;

  /// Time left before [onLocked] may be called again.
  double _noticeWait = 0;

  /// Whether the exit was locked when last looked at, and the time left of
  /// the flash that shows it coming open.
  bool _wasLocked = false;
  double _unlockFlash = 0;

  final Paint _doorPaint = Paint()..color = const Color(0xFF0B0806);
  final Paint _glowPaint = Paint();
  final Paint _framePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final Paint _barPaint = Paint()..color = const Color(0xFF5A4A44);

  /// Whether walking onto the exit is being refused.
  bool get locked => isLocked?.call() ?? false;

  @override
  Future<void> onLoad() async {
    _wasLocked = locked;
    sensor.onContactListener((player) {
      if (_used || player.isDead) return;
      if (locked) {
        if (_noticeWait > 0) return;
        _noticeWait = lockedNoticeInterval;
        onLocked?.call();
        return;
      }
      _used = true;
      onExit();
    });
    return super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (_noticeWait > 0) _noticeWait -= dt;
    if (_unlockFlash > 0) _unlockFlash -= dt;

    final nowLocked = locked;
    if (_wasLocked && !nowLocked) _unlockFlash = unlockFlashTime;
    _wasLocked = nowLocked;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect, _doorPaint);
    if (_wasLocked) {
      _renderLocked(canvas, rect);
      return;
    }
    final pulse = 0.5 + 0.5 * sin(_time * 3);
    _glowPaint.color = Color.fromRGBO(255, 196, 80, 0.25 + 0.45 * pulse);
    canvas.drawRect(rect.deflate(4), _glowPaint);
    _framePaint.color = Color.fromRGBO(255, 214, 110, 0.6 + 0.4 * pulse);
    canvas.drawRect(rect.deflate(1), _framePaint);
    if (_unlockFlash > 0) {
      // The lock has just come off: the whole doorway flares and settles.
      final flare = (_unlockFlash / unlockFlashTime).clamp(0.0, 1.0);
      _glowPaint.color = Color.fromRGBO(255, 244, 214, 0.85 * flare);
      canvas.drawRect(rect, _glowPaint);
    }
  }

  /// No glow, a dull red frame, and bars across the doorway.
  void _renderLocked(Canvas canvas, Rect rect) {
    _glowPaint.color = const Color.fromRGBO(140, 30, 24, 0.35);
    canvas.drawRect(rect.deflate(4), _glowPaint);
    for (final x in const [5.0, 11.0, 17.0]) {
      canvas.drawRect(Rect.fromLTWH(x, 2, 2, size.y - 4), _barPaint);
    }
    _framePaint.color = const Color.fromRGBO(170, 48, 40, 0.9);
    canvas.drawRect(rect.deflate(1), _framePaint);
  }
}
