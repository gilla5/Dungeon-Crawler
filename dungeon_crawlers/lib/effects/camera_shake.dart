import 'dart:math';

import 'package:bonfire/bonfire.dart';

/// Shakes the camera of [game] for [duration] seconds, at most [intensity]
/// world pixels either way.
void shakeCamera(
  BonfireGameInterface game, {
  required double intensity,
  double duration = 0.25,
}) {
  game.camera.viewfinder.add(
    CameraShake(intensity: intensity, duration: duration),
  );
}

/// A short, fading shake of the camera it is added to.
///
/// Bonfire has `camera.shake`, but that one ends by putting the camera back
/// where it was when the shake began. This game's camera follows the hero,
/// and a hero running out of a slam has moved on by then, so the picture
/// would jump back and catch up again. This one only ever adds its own
/// push and takes the same push away, so the camera is left exactly where
/// following the hero has put it.
///
/// It counts game time, so it stops with the game.
class CameraShake extends Component {
  CameraShake({required this.intensity, this.duration = 0.25});

  final double intensity;
  final double duration;

  double _time = 0;

  /// The push the camera has from this shake at the moment.
  final Vector2 _push = Vector2.zero();

  /// How far the camera is pushed [time] seconds into a shake. The same
  /// every time: a quick wobble that dies away to nothing at [duration].
  static Vector2 pushAt(
    double time, {
    required double intensity,
    required double duration,
  }) {
    if (time >= duration || duration <= 0) return Vector2.zero();
    final strength = intensity * (1 - time / duration);
    return Vector2(sin(time * 95), cos(time * 71)) * strength;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final Object? camera = parent;
    if (camera is! PositionProvider) return;
    _time += dt;
    final push = pushAt(_time, intensity: intensity, duration: duration);
    camera.position = camera.position + (push - _push);
    _push.setFrom(push);
    if (_time >= duration && !isRemoving) removeFromParent();
  }
}
