import 'enemy_type.dart';

/// What an enemy is doing.
enum EnemyState {
  /// Standing where it is. It has not noticed the hero, or cannot act.
  idle,

  /// Walking straight at the hero.
  chase,

  /// Standing still and showing that a strike is coming.
  windUp,

  /// Lunging. Whether the strike hit was settled as this began.
  strike,

  /// Standing still after a strike.
  recover,

  /// Defeated. Nothing brings it back.
  dead,
}

/// Decides what one enemy does from one frame to the next. It knows nothing
/// about the engine: the enemy's component tells it how far away the hero is
/// and whether the enemy may act, and does what [state] says.
class EnemyBrain {
  EnemyBrain(this.type);

  final EnemyType type;

  /// How long the lunge of a strike lasts, in seconds.
  static const double strikeTime = 0.15;

  EnemyState get state => _state;
  EnemyState _state = EnemyState.idle;

  /// Time left in the wind-up, strike or recovery under way.
  double _timeLeft = 0;

  /// Whether the enemy should be walking at the hero.
  bool get wantsToMove => _state == EnemyState.chase;

  /// How far through the wind-up the enemy is, from 0 to 1; 0 outside it.
  double get windUpProgress =>
      _state == EnemyState.windUp ? _progress(type.windUpTime) : 0;

  /// How far through the lunge the enemy is, from 0 to 1; 0 outside it.
  double get strikeProgress =>
      _state == EnemyState.strike ? _progress(strikeTime) : 0;

  /// A blow shoves the enemy back only while it is on the move or idle. One
  /// that has committed to a strike holds its ground, or every strike could
  /// be cancelled by hitting first.
  bool get canBeKnockedBack =>
      _state == EnemyState.idle ||
      _state == EnemyState.chase ||
      _state == EnemyState.recover;

  double _progress(double total) {
    if (total <= 0) return 1;
    return (1 - _timeLeft / total).clamp(0.0, 1.0);
  }

  /// Advances by [dt] seconds. [distance] is how far the hero is. [awake]
  /// is false when the enemy must not act: it is off screen, where the map
  /// has no walls to stop it, or there is no living hero.
  ///
  /// Returns true on the one frame a strike lands on the hero.
  bool tick(double dt, {required double distance, required bool awake}) {
    if (_state == EnemyState.dead) return false;
    if (!awake) {
      _state = EnemyState.idle;
      _timeLeft = 0;
      return false;
    }

    switch (_state) {
      case EnemyState.idle:
        if (distance <= type.noticeRadius) _state = EnemyState.chase;
      case EnemyState.chase:
        if (distance > type.loseRadius) {
          _state = EnemyState.idle;
        } else if (distance <= type.reach) {
          _state = EnemyState.windUp;
          _timeLeft = type.windUpTime;
        }
      case EnemyState.windUp:
        _timeLeft -= dt;
        if (_timeLeft <= 0) {
          _state = EnemyState.strike;
          _timeLeft = strikeTime;
          // The wind-up cannot be called off, but the hero may have used it
          // to get out of the way.
          return distance <= type.strikeReach;
        }
      case EnemyState.strike:
        _timeLeft -= dt;
        if (_timeLeft <= 0) {
          _state = EnemyState.recover;
          _timeLeft = type.recoverTime;
        }
      case EnemyState.recover:
        _timeLeft -= dt;
        if (_timeLeft <= 0) _state = EnemyState.chase;
      case EnemyState.dead:
        break;
    }
    return false;
  }

  /// A hit wakes an enemy that had not noticed the hero.
  void provoke() {
    if (_state == EnemyState.idle) _state = EnemyState.chase;
  }

  /// Stops the enemy for good.
  void die() {
    _state = EnemyState.dead;
    _timeLeft = 0;
  }
}
