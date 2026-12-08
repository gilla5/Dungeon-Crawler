import 'boss_type.dart';

/// What a boss is doing.
enum BossState {
  /// Standing where it is. It has not noticed the hero, or cannot act.
  idle,

  /// Walking straight at the hero.
  chase,

  /// Standing still and showing that a strike is coming.
  windUp,

  /// Lunging. Whether the strike hit was settled as this began.
  strike,

  /// Standing still while a ring on the floor shows where a slam will hit.
  slamWarning,

  /// Standing still after a strike or a slam.
  recover,

  /// Defeated. Nothing brings it back.
  dead,
}

/// The two ways a boss attacks.
enum BossAttack {
  /// One blow at a hero in front of it, to be guarded or stepped back from.
  strike,

  /// A shockwave all round it, to be walked out of.
  slam,
}

/// An attack coming down, on the frame it does.
class BossBlow {
  const BossBlow(this.attack, this.damage);

  final BossAttack attack;

  /// What it costs a hero who is not defending, or 0 if it missed.
  final double damage;

  bool get hit => damage > 0;
}

/// Decides what a boss does from one frame to the next: when it comes for
/// the hero, which of its attacks it uses, and when it flies into a rage.
/// Like [EnemyBrain] it knows nothing about the engine. The boss's component
/// tells it where things stand and does what [state] says.
///
/// Nothing in it is left to chance: a slam comes whenever one is due and the
/// hero is close enough, a strike otherwise. A player can learn the rhythm.
class BossBrain {
  BossBrain(this.type) : _slamWait = type.firstSlamDelay;

  final BossType type;

  /// How long the lunge of a strike lasts, in seconds.
  static const double strikeTime = 0.15;

  BossState get state => _state;
  BossState _state = BossState.idle;

  /// Time left in the wind-up, strike, slam warning or recovery under way.
  double _timeLeft = 0;

  /// Fighting time left before the next slam may start.
  double _slamWait;

  /// Whether it has ever noticed the hero. From then on the fight is on,
  /// and it comes for a hero anywhere in its arena.
  bool get hasEngaged => _hasEngaged;
  bool _hasEngaged = false;

  /// Whether it is in its second phase.
  bool get isEnraged => _isEnraged;
  bool _isEnraged = false;

  /// Whether the boss should be walking at the hero.
  bool get wantsToMove => _state == BossState.chase;

  /// How fast it walks, in pixels a second.
  double get speed => type.speedWhen(enraged: _isEnraged);

  /// How far through the wind-up of a strike it is, from 0 to 1; 0 outside
  /// it.
  double get windUpProgress =>
      _state == BossState.windUp ? _progress(type.windUpTime) : 0;

  /// How far through the lunge it is, from 0 to 1; 0 outside it.
  double get strikeProgress =>
      _state == BossState.strike ? _progress(strikeTime) : 0;

  /// How far through the warning of a slam it is, from 0 to 1; 0 outside
  /// it.
  double get slamProgress =>
      _state == BossState.slamWarning ? _progress(type.slamWarningTime) : 0;

  double _progress(double total) {
    if (total <= 0) return 1;
    return (1 - _timeLeft / total).clamp(0.0, 1.0);
  }

  /// Advances by [dt] seconds. [distance] is how far the hero is. [awake]
  /// is false when the boss must not act: it is off screen and out of the
  /// hero's reach, where the map has no walls to stop it, or there is no
  /// living hero. [heroInArena] is the leash: whether the hero is where
  /// the boss fights.
  ///
  /// Returns the attack that came down on this frame, if one did, hit or
  /// miss.
  BossBlow? tick(
    double dt, {
    required double distance,
    required bool awake,
    required bool heroInArena,
  }) {
    if (_state == BossState.dead) return null;
    if (!awake || !heroInArena) {
      // Whatever it was doing is called off. The wait for the next slam is
      // kept, so walking out and back in does not put it off.
      _state = BossState.idle;
      _timeLeft = 0;
      return null;
    }
    if (_slamWait > 0) _slamWait -= dt;

    switch (_state) {
      case BossState.idle:
        if (_hasEngaged || distance <= type.noticeRadius) _engage();
      case BossState.chase:
        if (_slamWait <= 0 && distance <= type.slamRange) {
          _state = BossState.slamWarning;
          _timeLeft = type.slamWarningTime;
        } else if (distance <= type.reach) {
          _state = BossState.windUp;
          _timeLeft = type.windUpTime;
        }
      case BossState.windUp:
        _timeLeft -= dt;
        if (_timeLeft <= 0) {
          _state = BossState.strike;
          _timeLeft = strikeTime;
          // The wind-up cannot be called off, but the hero may have used it
          // to get out of the way.
          return BossBlow(
            BossAttack.strike,
            distance <= type.strikeReach ? type.damage : 0,
          );
        }
      case BossState.strike:
        _timeLeft -= dt;
        if (_timeLeft <= 0) {
          _state = BossState.recover;
          _timeLeft = type.recoverTimeWhen(enraged: _isEnraged);
        }
      case BossState.slamWarning:
        _timeLeft -= dt;
        if (_timeLeft <= 0) {
          _state = BossState.recover;
          _timeLeft = type.slamRecoverTime;
          _slamWait = type.slamCooldownWhen(enraged: _isEnraged);
          // Only where the hero is as it comes down counts.
          return BossBlow(
            BossAttack.slam,
            distance <= type.slamRadius ? type.slamDamage : 0,
          );
        }
      case BossState.recover:
        _timeLeft -= dt;
        if (_timeLeft <= 0) _state = BossState.chase;
      case BossState.dead:
        break;
    }
    return null;
  }

  void _engage() {
    _state = BossState.chase;
    _hasEngaged = true;
  }

  /// Tells the brain the boss was hit and has [lifeFraction] (0 to 1) of
  /// its life left. A hit starts the fight if it had not started, and one
  /// that takes the boss to [BossType.enrageBelow] or under enrages it.
  void hurt(double lifeFraction) {
    if (_state == BossState.dead) return;
    if (_state == BossState.idle) _engage();
    // A blow that kills outright enrages nothing.
    if (_isEnraged || lifeFraction <= 0) return;
    if (lifeFraction <= type.enrageBelow) {
      _isEnraged = true;
      // The rage opens with a slam sooner, not later, than was coming.
      final cooldown = type.slamCooldownWhen(enraged: true);
      if (_slamWait > cooldown) _slamWait = cooldown;
    }
  }

  /// Stops the boss for good.
  void die() {
    _state = BossState.dead;
    _timeLeft = 0;
  }
}
