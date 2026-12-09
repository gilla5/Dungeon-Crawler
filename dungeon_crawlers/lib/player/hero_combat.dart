/// The hero's fighting rules: how hard a blow lands, how soon the next may
/// follow, and how long a raised guard lasts. Plain numbers and timers with
/// no engine in them. The hero's component calls [tick] every frame, so they
/// run on game time and stop while the game is paused.
///
/// They are the same for every character. They used to hang on animations:
/// a character with no attack sheet had no delay between blows at all, and
/// starting or stopping a walk cut the knight's swing and guard short.
class HeroCombat {
  /// Seconds from one blow to the next.
  static const double attackCooldown = 0.45;

  /// Seconds a guard stays up once raised, moving or not.
  static const double defendWindow = 0.6;

  /// Seconds after a guard drops before it can be raised again. Without it
  /// a player who kept pressing the button would be guarding all the time.
  static const double defendRecovery = 0.4;

  /// The share of a hit that gets through a guard.
  static const double defendedShare = 0.5;

  /// Damage of one blow: 5 for each point of the character's attack stat,
  /// plus what the equipped weapon adds and what the hero's level adds.
  static double attackDamage({
    required int attackStat,
    double weaponBonus = 0,
    double levelBonus = 0,
  }) {
    return attackStat * 5.0 + weaponBonus + levelBonus;
  }

  double _attackWait = 0;
  double _defendLeft = 0;
  double _defendWait = 0;

  bool get canAttack => _attackWait <= 0;

  bool get isDefending => _defendLeft > 0;

  bool get canDefend => _defendLeft <= 0 && _defendWait <= 0;

  /// Starts a blow if the last one is far enough back. Returns whether it
  /// did.
  bool startAttack() {
    if (!canAttack) return false;
    _attackWait = attackCooldown;
    return true;
  }

  /// Raises the guard unless it is up or only just came down. Returns
  /// whether it did.
  bool startDefend() {
    if (!canDefend) return false;
    _defendLeft = defendWindow;
    return true;
  }

  /// What a hit of [damage] costs right now: all of it, or the share that
  /// gets through a raised guard.
  double damageTaken(double damage) {
    return isDefending ? damage * defendedShare : damage;
  }

  /// Advances the timers by [dt] seconds.
  void tick(double dt) {
    if (_attackWait > 0) _attackWait -= dt;
    if (_defendWait > 0) _defendWait -= dt;
    if (_defendLeft > 0) {
      _defendLeft -= dt;
      if (_defendLeft <= 0) _defendWait = defendRecovery;
    }
  }
}
