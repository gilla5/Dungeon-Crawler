import 'dart:math';

/// Gets a body that walks straight at its target round something it has
/// walked into: a pillar with the hero on the far side of it.
///
/// Walking straight at the hero, a body slides along whatever is in the way
/// only as fast as its path is off square to it, and comes to rest pressed
/// flat against it. A boss that does that can be hit from behind a pillar
/// for as long as the player likes. This notices that the body is getting
/// nowhere and has it step sideways for a moment, far enough to clear a
/// pillar, before it goes straight again.
///
/// It knows nothing about the engine. Whoever moves the body tells it each
/// frame where the body is, where it is heading and how far it meant to
/// go, and moves the body the way ([wayX], [wayY]) says.
class Detour {
  /// How long the body's progress is watched before it is judged, in
  /// seconds. Not frame by frame: Bonfire lets a body into a wall on one
  /// frame and puts it back on another, so a body pressed against a wall
  /// shuffles a pixel to and fro. Long enough, too, that a bump against a
  /// corner on the way past is not taken for a wall.
  static const double patience = 0.3;

  /// A body that in that time has got less than this share of the way it
  /// meant to go, as the crow flies, is blocked.
  static const double blockedShare = 0.25;

  /// A blocked body that has still crept more than this share of the way
  /// it meant to go, sideways, shows which way round is the shorter.
  static const double creepShare = 0.05;

  /// Seconds one sidestep lasts, unless it is blocked itself. At the Forge
  /// Warden's 62 pixels a second that is 62 pixels. A pillar, two tiles
  /// long, is in the way of a body 24 pixels tall along 72 pixels, so from
  /// anywhere against it one end or the other is within 36.
  static const double length = 1;

  /// A body blocked within this many pixels of where its last sidestep
  /// began is back where it was: that sidestep did not get it round.
  static const double sameSpot = 24;

  /// The stretch of walking being watched: how long it has lasted, where it
  /// started and how far the body meant to go in it. No start, no stretch.
  double _time = 0;
  double _wanted = 0;
  double? _fromX;
  double? _fromY;

  /// Time left of the sidestep under way.
  double _left = 0;

  /// Where the last sidestep began and which way it went, if there has
  /// been one.
  double? _lastX;
  double? _lastY;
  double _lastWayX = 0;
  double _lastWayY = 0;

  double _wayX = 0;
  double _wayY = 0;

  /// Whether the body is going sideways and not at its target.
  bool get isSidestepping => _left > 0;

  /// The way the body should go, as a unit vector: the heading it was last
  /// given, or sideways from the heading it had as a sidestep began. A
  /// sidestep keeps to that line. Turning with the heading, it would bend
  /// back into the wall as the body moved along it.
  double get wayX => _wayX;
  double get wayY => _wayY;

  /// Advances by [dt] seconds for a body that is walking. It is at ([x],
  /// [y]) now, meant to cover [wanted] since the last call, and is heading
  /// along the unit vector ([headingX], [headingY]). ([homeX], [homeY]) is
  /// somewhere with room around it, for when nothing else says which way
  /// round to go.
  void walk(
    double dt, {
    required double x,
    required double y,
    required double wanted,
    required double headingX,
    required double headingY,
    required double homeX,
    required double homeY,
  }) {
    if (_left > 0) {
      _left -= dt;
      // Done: straight at the target again, watched from here.
      if (_left <= 0) _watchFrom(x, y);
    }
    final sidestepping = _left > 0;
    if (!sidestepping) {
      _wayX = headingX;
      _wayY = headingY;
    }

    final fromX = _fromX;
    final fromY = _fromY;
    if (fromX == null || fromY == null) {
      _watchFrom(x, y);
      return;
    }
    _time += dt;
    _wanted += wanted;
    if (_time < patience) return;

    final gone = sqrt(pow(x - fromX, 2) + pow(y - fromY, 2));
    final meant = _wanted;
    _watchFrom(x, y);
    if (gone >= meant * blockedShare) return;

    if (sidestepping) {
      // No way along the wall on this side. Straight again from here: a
      // sidestep that has met a wall has often passed the opening it was
      // after.
      _left = 0;
      _wayX = headingX;
      _wayY = headingY;
      return;
    }

    // Sideways is a quarter turn from the heading: clockwise is (-y, x).
    final lineX = -headingY;
    final lineY = headingX;
    // How far that way the body crept while it was blocked.
    final crept = lineX * (x - fromX) + lineY * (y - fromY);
    final double towards;
    if (crept.abs() > meant * creepShare) {
      // It slides towards being square on to its target. Near one end of
      // the obstacle that is towards that end: the short way round.
      towards = crept;
    } else if (_isBackAt(x, y)) {
      // Pressed flat where the last sidestep began: the other way.
      towards = -(lineX * _lastWayX + lineY * _lastWayY);
    } else {
      // Pressed flat. Whichever way points more nearly home.
      towards = lineX * (homeX - x) + lineY * (homeY - y);
    }
    final side = towards < 0 ? -1.0 : 1.0;
    _wayX = lineX * side;
    _wayY = lineY * side;
    _lastX = x;
    _lastY = y;
    _lastWayX = _wayX;
    _lastWayY = _wayY;
    _left = length;
  }

  /// Tells it the body is standing still this frame: it is not blocked,
  /// and a sidestep that was under way is over.
  void stand() {
    _left = 0;
    _fromX = null;
    _fromY = null;
  }

  bool _isBackAt(double x, double y) {
    final lastX = _lastX;
    final lastY = _lastY;
    if (lastX == null || lastY == null) return false;
    return sqrt(pow(x - lastX, 2) + pow(y - lastY, 2)) <= sameSpot;
  }

  void _watchFrom(double x, double y) {
    _fromX = x;
    _fromY = y;
    _time = 0;
    _wanted = 0;
  }
}
