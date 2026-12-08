/// The numbers that make one kind of enemy: how it looks, how much it takes
/// and deals, and how it fights. Plain data, so the rules can be tested and
/// tuned without a running game.
///
/// Distances are in world pixels (a tile is 24) between the middle of the
/// enemy's body and the middle of the hero's; times are in seconds.
class EnemyType {
  const EnemyType({
    required this.name,
    required this.idleAsset,
    required this.walkAsset,
    required this.maxLife,
    required this.damage,
    required this.speed,
    required this.noticeRadius,
    required this.reach,
    required this.windUpTime,
    required this.recoverTime,
    required this.potionDropChance,
    required this.xpReward,
    this.scale = 1.0,
    this.knockback = 0,
  });

  final String name;

  /// Sprite sheets, relative to `assets/images/`: one row of 100x100 frames,
  /// 6 for idle and 8 for the walk, drawn facing right.
  final String idleAsset;
  final String walkAsset;

  final double maxLife;

  /// What one strike costs a hero who is not defending.
  final double damage;

  /// Chasing speed, in pixels a second. The hero walks at 108.
  final double speed;

  /// How close the hero has to come before the enemy starts to chase.
  final double noticeRadius;

  /// How close the enemy gets before it stops and winds up a strike.
  final double reach;

  /// How long the warning before a strike lasts. This is the time the player
  /// has to step away or raise a guard.
  final double windUpTime;

  /// How long the enemy stands still after a strike, open to a counter.
  final double recoverTime;

  /// The chance, from 0 to 1, that it leaves a health potion when it dies.
  final double potionDropChance;

  /// Experience for defeating it.
  final int xpReward;

  /// Size next to a playable character drawn from the same kind of sheet.
  final double scale;

  /// How far, in pixels, a hit from the hero shoves it back. Zero for an
  /// enemy too heavy to move.
  final double knockback;

  /// How far a strike carries the enemy forward. The strike lands on a hero
  /// who is still within [strikeReach] when the wind-up ends.
  static const double lungeDistance = 14;

  /// A strike reaches as far as the enemy stood off plus its lunge, so one
  /// step back during the wind-up is enough to make it miss.
  double get strikeReach => reach + lungeDistance;

  /// The enemy gives up the chase beyond this distance.
  double get loseRadius => noticeRadius * 1.5;
}

/// Fast and frail: reaches the hero first, hits lightly, dies in two blows.
const bloodCrawler = EnemyType(
  name: 'Blood Crawler',
  idleAsset: 'characters/blood_monster_idle.png',
  walkAsset: 'characters/blood_monster_walk.png',
  maxLife: 40,
  damage: 6,
  speed: 80,
  noticeRadius: 144,
  reach: 30,
  windUpTime: 0.35,
  recoverTime: 0.7,
  potionDropChance: 0.25,
  xpReward: 10,
  scale: 0.9,
  knockback: 14,
);

/// The all-rounder: three blows to kill, a strike worth guarding against.
const vaultSentry = EnemyType(
  name: 'Vault Sentry',
  idleAsset: 'characters/soldier_idle.png',
  walkAsset: 'characters/soldier_walk.png',
  maxLife: 60,
  damage: 10,
  speed: 65,
  noticeRadius: 132,
  reach: 32,
  windUpTime: 0.5,
  recoverTime: 0.9,
  potionDropChance: 0.25,
  xpReward: 18,
  knockback: 10,
);

/// Slow, tough and heavy-handed. Its wind-up is longer than the hero's guard
/// lasts, so the guard has to be timed, and it is too heavy to shove back.
const orcBrute = EnemyType(
  name: 'Orc Brute',
  idleAsset: 'characters/orc_idle.png',
  walkAsset: 'characters/orc_walk.png',
  maxLife: 110,
  damage: 18,
  speed: 50,
  noticeRadius: 120,
  reach: 38,
  windUpTime: 0.8,
  recoverTime: 1.1,
  potionDropChance: 0.4,
  xpReward: 35,
  scale: 1.25,
);

/// Every kind of enemy in the game, weakest first.
const enemyTypes = [bloodCrawler, vaultSentry, orcBrute];
