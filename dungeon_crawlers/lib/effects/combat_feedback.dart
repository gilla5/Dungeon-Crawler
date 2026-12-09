import 'dart:math';
import 'dart:ui';

// How fighters with no attack, guard or hurt art show what they are doing:
// a wash of colour over the sprite, and a lean into the blow. The enemies
// and the four playable characters drawn from the same idle-and-walk sheets
// share these, so a warning looks the same whoever gives it.

/// Laid over an enemy that is winding up a strike. It deepens as the strike
/// comes closer.
const windUpTint = Color(0xFFFF3B30);

/// Flashed over a fighter for a moment when a blow lands on it.
const hurtTint = Color(0xCCFFFFFF);

/// Laid over a hero whose guard is up.
const guardTint = Color(0x8064B5F6);

/// The gold of a hero that has just gained a level: washed over it, fading,
/// and drawn as a ring spreading from its feet.
const levelUpTint = Color(0xFFFFD66E);

/// How long the flash of a blow landing lasts, in seconds.
const double hurtFlashTime = 0.12;

/// Washes everything drawn with [paint] in [tint], or clears the wash when
/// [tint] is null. The colour's alpha is the strength of the wash.
void applyTint(Paint paint, Color? tint) {
  paint.colorFilter = tint == null
      ? null
      : ColorFilter.mode(tint, BlendMode.srcATop);
}

/// The wash over an enemy [progress] (0 to 1) of the way through its
/// wind-up: faint at first, strong at the end, and pulsing so that it
/// catches the eye.
Color windUpTintAt(double progress) {
  final pulse = 0.5 + 0.5 * sin(progress * pi * 6);
  final strength = 0.25 + 0.45 * progress + 0.15 * pulse;
  return windUpTint.withValues(alpha: strength.clamp(0.0, 1.0));
}

/// Laid over a boss that is warning of a ground slam.
const slamTint = Color(0xFFFF9A3C);

/// Laid, faintly, over an enraged boss for as long as the rage lasts.
const enragedTint = Color(0x4DFF5722);

/// The wash over a boss [progress] (0 to 1) of the way through the warning
/// of a slam: it deepens steadily, as the ring on the floor fills.
Color slamTintAt(double progress) {
  return slamTint.withValues(alpha: (0.2 + 0.45 * progress).clamp(0.0, 1.0));
}

/// How far out a lunge is, from 0 to 1, when it is [progress] (0 to 1) of
/// the way through: out to full stretch at the middle and back again.
double lungeAt(double progress) => sin(pi * progress.clamp(0.0, 1.0));
