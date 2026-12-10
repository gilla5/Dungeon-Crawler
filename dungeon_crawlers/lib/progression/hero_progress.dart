import 'package:flutter/foundation.dart';

/// A [HeroProgress] at one moment: two plain numbers, so a failed level can
/// be undone with it and a save can store it.
@immutable
class ProgressSnapshot {
  const ProgressSnapshot({this.level = 1, this.xp = 0});

  /// The hero's level, from 1.
  final int level;

  /// Experience gained towards the next level. It starts again from nought
  /// at each level.
  final int xp;

  @override
  bool operator ==(Object other) {
    return other is ProgressSnapshot && other.level == level && other.xp == xp;
  }

  @override
  int get hashCode => Object.hash(level, xp);

  @override
  String toString() => 'ProgressSnapshot(level: $level, xp: $xp)';
}

/// How far the hero has come in one run: the level, the experience towards
/// the next, and what a level is worth. Plain numbers with no engine in
/// them. Notifies listeners on every change, so the HUD can follow it.
///
/// The numbers are set by what there is to kill. Everything in The Night
/// Vault is worth 281 XP together, with its boss, the Vault Keeper, and
/// the two sentries it calls in. The enemies of The Molten Depths before
/// the boss are worth 154, the two Blood Crawlers the Forge Warden calls in
/// 20, and the Warden itself 150: 605 in all. A hero who fights everything
/// reaches the Warden with 435 XP, which is level 4, and the kill makes it
/// level 5. One who runs past everything but the Vault Keeper, which has to
/// die for the vault's exit to open, arrives at level 1.
/// test/hero_progress_test.dart and test/progression_balance_test.dart work
/// the sums.
class HeroProgress extends ChangeNotifier {
  /// Starts at [level] with [xp] towards the next. Values that make no
  /// sense are corrected as [restore] corrects them.
  HeroProgress({int level = 1, int xp = 0}) {
    _set(level, xp);
  }

  /// Starts where [snapshot] was taken.
  HeroProgress.fromSnapshot(ProgressSnapshot snapshot)
    : this(level: snapshot.level, xp: snapshot.xp);

  /// The highest level. A whole run is worth level 5, so this is room to
  /// spare, and a limit on what a damaged save can ask for.
  static const int maxLevel = 8;

  /// Life of a level-1 hero, and what each level after that adds.
  static const double baseMaxLife = 100;
  static const double lifePerLevel = 10;

  /// What each level after the first adds to a blow.
  static const double damagePerLevel = 2;

  /// The experience it takes to go from [level] to the next: 50 for each
  /// level already reached, so 50, 100, 150 and so on. Nought at the highest
  /// level, from which there is nowhere to go.
  static int xpToNext(int level) {
    final from = _validLevel(level);
    return from >= maxLevel ? 0 : 50 * from;
  }

  /// All the experience it takes to reach [level] from the start of a run.
  static int totalXpFor(int level) {
    var total = 0;
    for (var l = 1; l < _validLevel(level); l++) {
      total += xpToNext(l);
    }
    return total;
  }

  /// The level a hero has reached who has gained [totalXp] since the start
  /// of a run.
  static int levelFor(int totalXp) {
    var level = 1;
    while (level < maxLevel && totalXp >= totalXpFor(level + 1)) {
      level++;
    }
    return level;
  }

  /// The most life a hero of [level] can have.
  static double maxLifeAt(int level) {
    return baseMaxLife + lifePerLevel * (_validLevel(level) - 1);
  }

  /// What a hero of [level] adds to every blow. Nothing at level 1.
  static double damageBonusAt(int level) {
    return damagePerLevel * (_validLevel(level) - 1);
  }

  static int _validLevel(int level) => level.clamp(1, maxLevel);

  int _level = 1;
  int _xp = 0;

  int get level => _level;

  /// Experience gained towards the next level. Always less than
  /// [xpForNextLevel], and nought at the highest level.
  int get xp => _xp;

  bool get isMaxLevel => _level >= maxLevel;

  /// The experience it takes to go from this level to the next, or nought
  /// at the highest level.
  int get xpForNextLevel => xpToNext(_level);

  /// How far along this level the hero is, from 0 to 1. Full at the
  /// highest level.
  double get fraction => isMaxLevel ? 1 : _xp / xpForNextLevel;

  double get maxLife => maxLifeAt(_level);

  double get damageBonus => damageBonusAt(_level);

  /// Adds [amount] experience and returns how many levels that gained,
  /// which is more than one when the award is big enough: the boss's is.
  ///
  /// What is over at a level-up counts towards the next level. At the
  /// highest level experience stops counting: there is nothing left for it
  /// to buy, and a bar that kept filling would promise something. An amount
  /// of nought or less is ignored.
  int gainXp(int amount) {
    if (amount <= 0 || isMaxLevel) return 0;
    final before = _level;
    _xp += amount;
    while (!isMaxLevel && _xp >= xpForNextLevel) {
      _xp -= xpForNextLevel;
      _level++;
    }
    if (isMaxLevel) _xp = 0;
    notifyListeners();
    return _level - before;
  }

  ProgressSnapshot snapshot() => ProgressSnapshot(level: _level, xp: _xp);

  /// Goes back to [snapshot]. A level outside 1 to [maxLevel] becomes the
  /// nearest that is allowed, and experience the nearest amount that level
  /// can hold: this may be reading a save, which may hold anything.
  void restore(ProgressSnapshot snapshot) {
    _set(snapshot.level, snapshot.xp);
    notifyListeners();
  }

  void _set(int level, int xp) {
    _level = _validLevel(level);
    // One short of a level-up at most. Restoring does not gain levels.
    final most = isMaxLevel ? 0 : xpForNextLevel - 1;
    _xp = xp.clamp(0, most);
  }
}
