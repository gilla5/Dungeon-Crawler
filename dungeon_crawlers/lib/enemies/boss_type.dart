import 'dart:math';

import 'enemy_spawns.dart';
import 'enemy_type.dart';

/// The room a boss is kept to, as a block of world pixels (a tile is 24).
/// Plain numbers, so the leash can be tested without a running game.
class BossArena {
  const BossArena({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.doorstep,
    this.standOff = 0,
  });

  /// The edges of the room's floor. The boss's body never leaves them.
  final double left;
  final double top;
  final double right;
  final double bottom;

  /// How far outside the room a hero is still in the fight. The boss does
  /// not follow them out, but it does not forget them either: a blow it
  /// had begun is finished, and can land on a hero who has only stepped
  /// onto the sill. It has to be further than a hero's blow reaches (about
  /// 57 pixels): a boss that has given up stays where it stands, which may
  /// be at the edge of its room, and from any nearer it could be hit.
  final double doorstep;

  /// How far back from an edge of the room the middle of the boss keeps
  /// while the hero is out beyond that edge. See [keepX].
  final double standOff;

  /// Whether a hero whose body is centred on ([x], [y]) is in the fight.
  bool holdsHero(double x, double y) {
    return x >= left - doorstep &&
        x <= right + doorstep &&
        y >= top - doorstep &&
        y <= bottom + doorstep;
  }

  /// Whether a body centred on ([x], [y]) is in the room itself.
  bool holds(double x, double y) {
    return x >= left && x <= right && y >= top && y <= bottom;
  }

  /// Where the middle of a body [width] wide has to be, given that it wants
  /// to be at [x], for the whole body to be in the room.
  ///
  /// [heroX] is where the middle of the hero is, if that is to count. While
  /// the hero is out beyond one side of the room the boss keeps [standOff]
  /// back from that side. It cannot follow them out, and a boss standing at
  /// its doorway for a hero in the corridor would be in reach of their
  /// blows and unable to answer: its strike is shorter than theirs, which
  /// only works out where it can walk up to them. It would also be a plug
  /// in the only way in.
  double keepX(double x, double width, {double? heroX}) {
    var least = left + width / 2;
    var most = right - width / 2;
    if (heroX != null && heroX < left) least = max(least, left + standOff);
    if (heroX != null && heroX > right) most = min(most, right - standOff);
    return x.clamp(least, most);
  }

  /// As [keepX], for a body [height] tall that wants to be at [y] while
  /// the middle of the hero is at [heroY].
  double keepY(double y, double height, {double? heroY}) {
    var least = top + height / 2;
    var most = bottom - height / 2;
    if (heroY != null && heroY < top) least = max(least, top + standOff);
    if (heroY != null && heroY > bottom) most = min(most, bottom - standOff);
    return y.clamp(least, most);
  }
}

/// The numbers that make a boss. It is an enemy with more to it: the fields
/// of [EnemyType] describe its body and its ordinary strike, and the ones
/// here its second attack, the rage it falls into when half beaten, and the
/// room it guards.
///
/// As there, distances are in world pixels between the middle of the boss's
/// body and the middle of the hero's, and times are in seconds.
class BossType extends EnemyType {
  const BossType({
    required super.name,
    required super.idleAsset,
    required super.walkAsset,
    required super.maxLife,
    required super.damage,
    required super.speed,
    required super.noticeRadius,
    required super.reach,
    required super.windUpTime,
    required super.recoverTime,
    required super.potionDropChance,
    required super.xpReward,
    required super.scale,
    required this.bodyWidth,
    required this.bodyHeight,
    required this.hurtWidth,
    required this.hurtHeight,
    required this.slamDamage,
    required this.slamRadius,
    required this.slamRange,
    required this.slamWarningTime,
    required this.slamRecoverTime,
    required this.slamCooldown,
    required this.firstSlamDelay,
    required this.enrageBelow,
    required this.enragedSpeedFactor,
    required this.enragedRecoverTime,
    required this.enragedSlamCooldown,
    required this.spawnX,
    required this.spawnY,
    required this.arena,
    this.summons = const [],
  });

  /// The collision box, in the middle of the drawn body. It does not grow
  /// with the sprite: the gaps between the pillars, braziers and chests of
  /// the forge room are two tiles wide, and a body much over one tile jams
  /// in them.
  final double bodyWidth;
  final double bodyHeight;

  /// The box a hero's blow has to touch, around the same middle: the drawn
  /// body from skull to feet. With only the small collision box to aim at,
  /// blows that plainly land on the sprite would miss.
  final double hurtWidth;
  final double hurtHeight;

  /// What a ground slam costs a hero who is not defending.
  final double slamDamage;

  /// The slam hits a hero within this distance when it comes down, and
  /// nobody further off.
  final double slamRadius;

  /// The boss slams when it is due and the hero is at least this close.
  /// Less than [slamRadius], so that a slam always starts with the hero
  /// inside the ring and having to get out of it.
  final double slamRange;

  /// How long the ring on the floor warns before the slam comes down. This
  /// is the time the player has to walk out of it.
  final double slamWarningTime;

  /// How long the boss stands still after a slam, open to a counter.
  final double slamRecoverTime;

  /// The least time from one slam to the next, and how long into a fight
  /// the first one comes.
  final double slamCooldown;
  final double firstSlamDelay;

  /// The share of its life, from 0 to 1, at or below which the boss is
  /// enraged. There is no way back.
  final double enrageBelow;

  /// What the rage changes: it walks faster, rests less after a strike and
  /// slams more often.
  final double enragedSpeedFactor;
  final double enragedRecoverTime;
  final double enragedSlamCooldown;

  /// Where the middle of its body is when the level starts.
  final double spawnX;
  final double spawnY;

  final BossArena arena;

  /// The enemies it calls in, once, as the rage starts.
  final List<EnemySpawn> summons;

  /// Walking speed for the state it is in.
  double speedWhen({required bool enraged}) {
    return enraged ? speed * enragedSpeedFactor : speed;
  }

  /// Rest after a strike for the state it is in.
  double recoverTimeWhen({required bool enraged}) {
    return enraged ? enragedRecoverTime : recoverTime;
  }

  /// Time between slams for the state it is in.
  double slamCooldownWhen({required bool enraged}) {
    return enraged ? enragedSlamCooldown : slamCooldown;
  }
}

/// Guards the exit of The Molten Depths from the middle of the forge room.
///
/// It is drawn from the playable Demon's sheets at 2.6 times the size, which
/// stands it a little over one and a half times as tall as the Dark Knight.
///
/// The numbers are set for a hero with 100 life whose blow does 20 to 25
/// every 0.45 s, or 10 more with the Ember Blade. 480 life is 20 blows from
/// the Dark Knight (14 with the blade): nine seconds if every one landed
/// the moment it could. Standing in front of it for those nine seconds
/// costs four strikes and a slam, 105 life, so it cannot be won that way
/// bare-handed. Guarding or stepping back from the strikes and walking out
/// of the slams is what wins. test/boss_brain_test.dart works the sums.
///
/// That hero is at level 1, having run past everything but the Vault
/// Keeper, which is not worth a level on its own. One who fought
/// everything on the way arrives at level 4, with 130 life and 6 more to a
/// blow: standing in front of it still costs that hero 85 to 105 life
/// bare-handed and 65 with the blade. test/progression_balance_test.dart
/// works those.
const forgeWarden = BossType(
  name: 'Forge Warden',
  idleAsset: 'characters/demon_idle.png',
  walkAsset: 'characters/demon_walk.png',
  maxLife: 480,
  damage: 20,
  speed: 62,
  noticeRadius: 150,
  reach: 46,
  windUpTime: 0.7,
  recoverTime: 1.0,
  // Always leaves a potion: the reward for the fight.
  potionDropChance: 1,
  xpReward: 150,
  scale: 2.6,
  bodyWidth: 28,
  bodyHeight: 24,
  // A blow reaches 49 pixels square on, so it lands from up to 71 away:
  // from outside the strike's reach of 60. That is the opening a hero who
  // steps back from a strike is given, and no more than that, because the
  // boss walks up to whoever is hitting it. Where it could not, it must not
  // be in reach at all: see the arena's stand-off.
  hurtWidth: 44,
  hurtHeight: 40,
  slamDamage: 25,
  // Three tiles.
  slamRadius: 72,
  slamRange: 60,
  slamWarningTime: 1.0,
  slamRecoverTime: 1.2,
  slamCooldown: 6,
  firstSlamDelay: 3,
  enrageBelow: 0.5,
  // 84 pixels a second: still slower than the hero's 108.
  enragedSpeedFactor: 1.35,
  enragedRecoverTime: 0.6,
  enragedSlamCooldown: 3.5,
  // On the line down the middle of the room, which runs between tile
  // columns 31 and 32, in row 12: between the entrance and the exit.
  spawnX: 768,
  spawnY: 300,
  // The forge room: tile columns 20 to 43, rows 3 to 16. Rock and lava
  // close it on every side but the two-tile doorway in its bottom wall.
  // The stand-off is four tiles. A blow from the doorway reaches 57 pixels
  // at most, struck on the slant, and the box it lands on 22 back towards
  // it: 79. The line that leaves the boss on is half a tile below where it
  // starts.
  arena: BossArena(
    left: 480,
    top: 72,
    right: 1056,
    bottom: 408,
    doorstep: 72,
    standOff: 96,
  ),
  // Either side of the entrance, behind a hero who has come in to fight.
  summons: [EnemySpawn(bloodCrawler, 27, 15), EnemySpawn(bloodCrawler, 36, 15)],
);

/// Guards the exit of The Night Vault from the top of the great hall: the
/// first boss, and the lesser one.
///
/// It is drawn from the soldier sheets the Vault Sentries use, at 2.4 times
/// the size: a head shorter than the Forge Warden, half as tall again as
/// the Dark Knight.
///
/// It fights as the Forge Warden does, but slower and with more warning,
/// and it is set for a hero at level 1, which is where one who runs past
/// everything meets it. 340 life is 14 blows from the Dark Knight and 17
/// from the weakest hero. Standing in front of it for those six to eight
/// seconds costs 54 to 70 life, before the sentries it calls in strike:
/// it can be won that way, but only just. Guarding the strikes and walking
/// out of the slams costs 16 to 24. test/boss_brain_test.dart works the
/// sums.
///
/// It is worth less than a level on its own, so that killing it does not
/// carry a hero who ran past everything else to the Forge Warden at level
/// 2: see `forgeWarden`. test/progression_balance_test.dart works those.
const vaultKeeper = BossType(
  name: 'Vault Keeper',
  idleAsset: 'characters/soldier_idle.png',
  walkAsset: 'characters/soldier_walk.png',
  maxLife: 340,
  damage: 16,
  speed: 58,
  noticeRadius: 150,
  reach: 44,
  windUpTime: 0.75,
  recoverTime: 1.1,
  // Always leaves a potion: the reward for the fight.
  potionDropChance: 1,
  xpReward: 45,
  scale: 2.4,
  bodyWidth: 26,
  bodyHeight: 24,
  // The drawn soldier, which is narrower than the demon.
  hurtWidth: 34,
  hurtHeight: 38,
  slamDamage: 22,
  // Three tiles.
  slamRadius: 72,
  slamRange: 60,
  slamWarningTime: 1.1,
  slamRecoverTime: 1.3,
  slamCooldown: 7,
  firstSlamDelay: 3.5,
  enrageBelow: 0.5,
  // 75 pixels a second: still slower than the hero's 108.
  enragedSpeedFactor: 1.3,
  enragedRecoverTime: 0.7,
  enragedSlamCooldown: 4.5,
  // On the line down the middle of the hall, which runs between tile
  // columns 54 and 55, in row 15: just below the niche the exit is in.
  spawnX: 1320,
  spawnY: 372,
  // The great hall, with its exit niche and the funnel below it: tile
  // columns 36 to 73, rows 11 to 45. Walls close it on every side but the
  // two-tile corridor that comes up into its bottom. The stand-off is four
  // tiles, as the forge room's is.
  arena: BossArena(
    left: 864,
    top: 264,
    right: 1776,
    bottom: 1104,
    doorstep: 72,
    standOff: 96,
  ),
  // The two sentries that used to stand at the hall's entrance.
  summons: [EnemySpawn(vaultSentry, 47, 34), EnemySpawn(vaultSentry, 62, 34)],
);
