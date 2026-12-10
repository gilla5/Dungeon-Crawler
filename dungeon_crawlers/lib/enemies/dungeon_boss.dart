import 'dart:math';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/painting.dart';

import '../audio/game_audio.dart';
import '../effects/camera_shake.dart';
import '../effects/combat_feedback.dart';
import '../effects/slam_effect.dart';
import '../effects/slash_effect.dart';
import '../inventory/inventory.dart';
import '../objects/item_pickup.dart';
import '../player/wall_contact.dart';
import 'boss_brain.dart';
import 'boss_status.dart';
import 'boss_type.dart';
import 'detour.dart';
import 'dungeon_enemy.dart';
import 'enemy_type.dart';
import 'potion_drop.dart';

/// The boss of a dungeon: it keeps to its room, comes for a hero who enters
/// it, and fights with a strike and a ground slam, harder once it is half
/// beaten.
///
/// What it does is decided by its [brain], which knows nothing of the
/// engine, as a [DungeonEnemy]'s is. This class is the body. It is not a
/// [DungeonEnemy] itself: a level's enemies are counted and looked up as
/// that, and the boss is not one of them.
///
/// It walks straight at the hero, round a pillar that is in the way (see
/// [Detour]), and never out of its room. A hero who steps out into the
/// corridor cannot draw it after them: it keeps back up the room, out of
/// their reach and clear of the doorway, until they come in again (see
/// [BossArena.keepX]). One who goes further is given up on.
///
/// It is drawn from the same kind of sheets as they are, with only an idle
/// and a walk, so the rest is shown in code: a red wash and a lean back for
/// the strike, a rise and a ring on the floor for the slam, a glow while it
/// is enraged.
class DungeonBoss extends SimpleEnemy with WithCollision {
  DungeonBoss({
    required this.type,
    this.tileSize = 24,
    this.onStatus,
    this.onDefeated,
    this.onMinionDefeated,
    this.onPickup,
    Random? random,
  }) : brain = BossBrain(type),
       _random = random ?? Random(),
       super(
         position:
             Vector2(type.spawnX, type.spawnY) -
             _bodyCentreIn(DungeonEnemy.spriteSize(type, tileSize)),
         size: DungeonEnemy.spriteSize(type, tileSize),
         life: type.maxLife,
         speed: type.speed,
         animation: SimpleDirectionAnimation(
           // A little slower than the small enemies move: it is heavy.
           idleRight: DungeonEnemy.loadSheet(
             type.idleAsset,
             frames: 6,
             stepTime: 0.16,
           ),
           runRight: DungeonEnemy.loadSheet(
             type.walkAsset,
             frames: 8,
             stepTime: 0.12,
           ),
         ),
       ) {
    life.onReceiveDamageListener(_onHit);
    life.onRemoveLifeListener(_onLifeLost);
    life.onDieListener(_onDie);
    collision.onBlockMovementListener(_isBlockedBy);
  }

  final BossType type;
  final double tileSize;

  /// Called when the fight starts and each time the boss's life or mood
  /// changes after that, with what a health bar should show.
  final void Function(BossStatus status)? onStatus;

  /// Called once, as the boss dies.
  final void Function(BossType type)? onDefeated;

  /// Given to the enemies the boss calls in, as their `onDefeated`.
  final void Function(EnemyType type)? onMinionDefeated;

  /// Given to the potion the boss leaves behind and to the enemies it calls
  /// in, so picking a potion up reaches whoever keeps the inventory.
  final void Function(GameItem item)? onPickup;

  /// The decisions. Public so a test can read what the boss is doing.
  final BossBrain brain;

  /// Rolls for the potion it leaves, as a [DungeonEnemy]'s does.
  final Random _random;

  /// How long the fade of a dead boss lasts before it is removed. Longer
  /// than an ordinary enemy's: this is the end of the dungeon.
  static const double deathTime = 1.2;

  /// No hero's blow comes from further than this from the box it lands on,
  /// in world pixels. The blow is a box 0.6 of the hero's sprite, 60 pixels
  /// at its longest, turned to face the way the hero does, with its middle
  /// 23.5 pixels from the middle of the hero: that and half its diagonal
  /// are 63.4.
  static const double heroReach = 64;

  /// How far the boss leans away from the hero by the end of a wind-up, and
  /// how far it rises off the floor by the end of a slam's warning.
  static const double _rearBack = 6;
  static const double _rise = 12;

  /// Where the middle of the collision box is, as fractions of the sprite
  /// box: where an ordinary enemy's is, the middle of the drawn body. The
  /// same either side of the middle because the sprite is mirrored to face
  /// left.
  static const _bodyCentreX = 0.5;
  static const _bodyCentreY = 0.51;

  /// Unit vector from the boss to where the hero stood as the wind-up
  /// began. The lean and the lunge follow it.
  Vector2 _aim = Vector2(1, 0);

  double _hurtFlash = 0;
  double _deathClock = 0;

  /// Runs while the boss lives, for the pulse of its glow.
  double _time = 0;

  /// The warning of the slam under way, if there is one.
  SlamEffect? _ring;

  /// What the page was last told.
  BossStatus? _reported;

  /// Gets it round a pillar or a brazier that is between it and the hero.
  final Detour _detour = Detour();

  /// How fast it was told to go a frame ago: what [_detour] judges its
  /// progress against.
  double _orderedSpeed = 0;

  final Paint _glow = Paint();

  static Vector2 _bodyCentreIn(Vector2 size) {
    return Vector2(size.x * _bodyCentreX, size.y * _bodyCentreY);
  }

  /// The middle of the collision box, in world pixels.
  Vector2 get bodyCentre => rectCollision.center.toVector2();

  /// How far the sprite is drawn from where the body really is. Only the
  /// drawing moves, as with a [DungeonEnemy].
  Vector2 get lungeOffset {
    switch (brain.state) {
      case BossState.windUp:
        return _aim * (-_rearBack * brain.windUpProgress);
      case BossState.strike:
        return _aim * (EnemyType.lungeDistance * lungeAt(brain.strikeProgress));
      case BossState.slamWarning:
        return Vector2(0, -_rise * brain.slamProgress);
      case BossState.idle:
      case BossState.chase:
      case BossState.recover:
      case BossState.dead:
        return Vector2.zero();
    }
  }

  /// What a hero's blow has to touch. Bonfire would use the collision box,
  /// which is kept small so the boss can get about its room; this is the
  /// drawn body.
  @override
  Rect rectAttackable() {
    return Rect.fromCenter(
      center: rectCollision.center,
      width: type.hurtWidth,
      height: type.hurtHeight,
    );
  }

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    // A hitbox can only be added once the boss is in a game.
    final body = Vector2(type.bodyWidth, type.bodyHeight);
    add(RectangleHitbox(position: _bodyCentreIn(size) - body / 2, size: body));
    return super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!hasGameRef) return;
    if (isDead) {
      _fadeAway(dt);
      return;
    }
    _stayInRoom();
    _time += dt;
    if (_hurtFlash > 0) _hurtFlash -= dt;

    final hero = gameRef.player;
    final heroAt = hero?.rectCollision.center.toVector2();
    final toHero = heroAt == null ? Vector2.zero() : heroAt - bodyCentre;
    final distance = toHero.length;
    final awake =
        hero != null &&
        heroAt != null &&
        !hero.isDead &&
        (_isOnScreen || _isInReachOf(heroAt));
    final heroInArena =
        heroAt != null && type.arena.holdsHero(heroAt.x, heroAt.y);

    final before = brain.state;
    final blow = brain.tick(
      dt,
      distance: distance,
      awake: awake,
      heroInArena: heroInArena,
    );
    // The blow first: a slam that has landed turns its ring into the burst,
    // and the change of state below removes a ring that is still a warning.
    if (blow != null) _land(blow, hero);
    if (brain.state != before) _onStateChanged(toHero, distance);
    _ring?.progress = brain.slamProgress;

    final step = brain.wantsToMove && heroAt != null && distance > 0
        ? _stepTowards(toHero / distance, heroAt, dt)
        : _stand();
    if (step.length2 > 1) {
      collision.bodyType = BodyType.dynamic;
      velocity = step;
      _orderedSpeed = step.length;
    } else {
      // Standing, it is too heavy to be shouldered about: Bonfire moves the
      // hero out of a body of this kind and leaves the body where it is.
      collision.bodyType = BodyType.static;
      if (!velocity.isZero()) stop();
      _orderedSpeed = 0;
    }

    _updateTint();
    if (_reported == null) _reportStatus();
  }

  /// The velocity for this frame of a boss that is after a hero at
  /// [heroAt], in the direction [heading], a unit vector.
  ///
  /// Straight at the hero, as a rule. Bonfire takes out whatever part of
  /// that points into a wall, so the boss slides along it; pressed flat
  /// against a pillar it would not slide at all, and then [_detour] has it
  /// step sideways until it is clear.
  Vector2 _stepTowards(Vector2 heading, Vector2 heroAt, double dt) {
    final centre = bodyCentre;
    _detour.walk(
      dt,
      x: centre.x,
      y: centre.y,
      wanted: _orderedSpeed * dt,
      headingX: heading.x,
      headingY: heading.y,
      // Where it started: the middle of the room, clear on every side.
      homeX: type.spawnX,
      homeY: type.spawnY,
    );
    final way = Vector2(_detour.wayX, _detour.wayY);
    return _withinRoom(way * brain.speed, heroAt, dt);
  }

  /// No velocity, for a boss that has no wish to move. A sidestep that
  /// was under way is over.
  Vector2 _stand() {
    _detour.stand();
    return Vector2.zero();
  }

  /// [wanted], changed as little as will keep the body where the arena
  /// lets it be this frame with the hero at [heroAt]: in the room, and
  /// back from the doorway while the hero is out beyond it.
  ///
  /// A boss that has come as far as it may is left with nothing, and
  /// stands. One that is further down the room than it may now be, because
  /// the hero it had followed to the doorway has just stepped out, is
  /// turned round and walks back.
  Vector2 _withinRoom(Vector2 wanted, Vector2 heroAt, double dt) {
    if (dt <= 0) return wanted;
    final arena = type.arena;
    final centre = bodyCentre;
    final x = arena.keepX(
      centre.x + wanted.x * dt,
      type.bodyWidth,
      heroX: heroAt.x,
    );
    final y = arena.keepY(
      centre.y + wanted.y * dt,
      type.bodyHeight,
      heroY: heroAt.y,
    );
    // What gets it there in this one frame, which for the walk back is a
    // jump: no faster than it walks, then. Each way on its own first, so
    // that it still makes across the room for the hero as it backs off, and
    // slides off a pillar it has backed into.
    final speed = brain.speed;
    return Vector2(
      ((x - centre.x) / dt).clamp(-speed, speed),
      ((y - centre.y) / dt).clamp(-speed, speed),
    )..clampLength(0, speed);
  }

  /// The map only has walls around what the camera shows, so a boss that
  /// moved while off screen would walk through them. It does nothing there.
  bool get _isOnScreen {
    return gameRef.camera.visibleWorldRect.overlaps(rectCollision);
  }

  /// Whether a hero whose body is centred on [heroAt] is near enough to
  /// hit the boss. Such a boss is awake whether it is on screen or not.
  ///
  /// It can be off screen and in reach: zoomed in on a wide phone the
  /// screen shows 58 pixels either side of its middle, the camera trails up
  /// to 38 behind a hero on the move, and the blow lands on a box bigger
  /// than the one the boss collides with. A boss that slept through that
  /// could be killed without lifting a hand. The walls are there for it to
  /// move among: the hero is on screen, and the map is built 144 screen
  /// pixels beyond the edge of that (Bonfire's `cameraRectWithSpacing`).
  bool _isInReachOf(Vector2 heroAt) {
    return rectAttackable().inflate(heroReach).contains(heroAt.toOffset());
  }

  /// Walls keep the boss in its room on every side but one: the doorway.
  /// It does not walk out through that, as [_withinRoom] sees to; this is
  /// for a boss that something else has moved, such as a hero shouldering
  /// it along as it walks. Only the room's own edges: a boss that has to
  /// back away from the doorway walks, and is not put.
  void _stayInRoom() {
    final centre = bodyCentre;
    final x = type.arena.keepX(centre.x, type.bodyWidth);
    final y = type.arena.keepY(centre.y, type.bodyHeight);
    if (x == centre.x && y == centre.y) return;
    position += Vector2(x - centre.x, y - centre.y);
  }

  void _onStateChanged(Vector2 toHero, double distance) {
    // Whatever it does next, a warning that did not end in a slam is over.
    if (brain.state != BossState.slamWarning) _dropRing();

    switch (brain.state) {
      case BossState.windUp:
        if (distance > 0) _aim = toHero / distance;
        _face(left: _aim.x < 0);
      case BossState.strike:
        gameRef.add(
          SlashEffect(
            fighter: this,
            direction: atan2(_aim.y, _aim.x),
            offset: type.reach * 0.4,
            reach: type.reach * 0.6,
            color: const Color(0xFFFF8A80),
          ),
        );
      case BossState.slamWarning:
        _face(left: toHero.x < 0);
        final ring = SlamEffect(centre: bodyCentre, radius: type.slamRadius);
        _ring = ring;
        gameRef.add(ring);
      case BossState.idle:
      case BossState.chase:
      case BossState.recover:
      case BossState.dead:
        break;
    }
  }

  /// An attack has come down. A slam shakes the room whether or not it
  /// caught the hero.
  void _land(BossBlow blow, Player? hero) {
    if (blow.attack == BossAttack.slam) {
      _ring?.land();
      _ring = null;
      shakeCamera(gameRef, intensity: 5);
      // As it lands, like the shake, and not at the warning.
      gameSounds.play(Sfx.bossSlam);
    }
    if (blow.hit) {
      // Through the hero's own life, so a raised guard halves it.
      hero?.life.handleAttack(AttackOriginEnum.ENEMY, blow.damage, type.name);
    }
  }

  void _dropRing() {
    final ring = _ring;
    _ring = null;
    if (ring != null && !ring.hasLanded) ring.removeFromParent();
  }

  /// Turns a standing boss to face the hero. Bonfire only turns a sprite
  /// once it has walked for a few frames.
  void _face({required bool left}) {
    final wanted = left ? Direction.left : Direction.right;
    direction = wanted;
    hDirection = wanted;
    directionAnimation.playIdleAnimation();
  }

  void _updateTint() {
    if (_hurtFlash > 0) {
      applyTint(paint, hurtTint);
    } else if (brain.state == BossState.windUp) {
      applyTint(paint, windUpTintAt(brain.windUpProgress));
    } else if (brain.state == BossState.slamWarning) {
      applyTint(paint, slamTintAt(brain.slamProgress));
    } else if (brain.isEnraged) {
      applyTint(paint, enragedTint);
    } else {
      applyTint(paint, null);
    }
  }

  void _onHit(AttackOriginEnum attacker, double damage, dynamic id) {
    _hurtFlash = hurtFlashTime;
    if (attacker == AttackOriginEnum.PLAYER_OR_ALLY) gameSounds.play(Sfx.hit);
    util.showDamage(
      damage,
      config: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: Color(0xFFFFFFFF),
      ),
    );
  }

  /// Bonfire calls this once the damage has been taken off, and before it
  /// checks whether the boss is dead.
  void _onLifeLost(double lost) {
    final wasEnraged = brain.isEnraged;
    brain.hurt(life.value / life.max);
    if (brain.isEnraged && !wasEnraged) _onEnraged();
    _reportStatus();
  }

  /// The second phase begins: help arrives, once.
  void _onEnraged() {
    if (!hasGameRef) return;
    shakeCamera(gameRef, intensity: 3);
    for (final spawn in type.summons) {
      gameRef.add(
        DungeonEnemy(
          type: spawn.type,
          bodyCentre: Vector2(
            spawn.centreX(tileSize),
            spawn.centreY(tileSize),
          ),
          tileSize: tileSize,
          onDefeated: onMinionDefeated,
          onPickup: onPickup,
        ),
      );
    }
  }

  /// Tells the page how the fight stands, once it has started. Not for the
  /// blow that kills: [onDefeated] follows that at once.
  void _reportStatus() {
    if (!brain.hasEngaged || life.value <= 0) return;
    final status = BossStatus(
      name: type.name,
      life: life.value,
      maxLife: life.max,
      enraged: brain.isEnraged,
    );
    if (status == _reported) return;
    _reported = status;
    onStatus?.call(status);
  }

  void _onDie() {
    brain.die();
    _dropRing();
    collision.bodyType = BodyType.static;
    if (!velocity.isZero()) stop();
    applyTint(paint, null);
    gameSounds.play(Sfx.enemyDeath);

    if (hasGameRef) {
      shakeCamera(gameRef, intensity: 7, duration: 0.5);
      gameRef.add(
        SlamEffect(
          centre: bodyCentre,
          radius: type.slamRadius * 0.6,
          color: const Color(0xFFFFD66E),
        )..land(),
      );
      final onPickup = this.onPickup;
      if (onPickup != null && dropsPotion(type.potionDropChance, _random)) {
        // A pickup is walked over, not into: it cannot block the exit.
        gameRef.add(
          ItemPickup(
            position: bodyCentre - Vector2.all(tileSize / 2),
            item: healthPotion,
            onPickup: onPickup,
          ),
        );
      }
    }
    onDefeated?.call(type);
  }

  void _fadeAway(double dt) {
    _deathClock += dt;
    opacity = (1 - _deathClock / deathTime).clamp(0.0, 1.0);
    if (_deathClock >= deathTime && !isRemoving) removeFromParent();
  }

  /// A dead boss is in the world until it has faded, and must not be in
  /// the way of a hero making for the exit meanwhile. Bonfire asks both
  /// bodies of a collision, so saying no here lets the hero through.
  bool _isBlockedBy(Set<Vector2> intersectionPoints, GameComponent other) {
    if (isDead) return false;
    return solidContact(this, other);
  }

  @override
  void render(Canvas canvas) {
    final centre = _bodyCentreIn(size);
    if (brain.isEnraged && !isDead) _renderGlow(canvas, centre);

    final offset = lungeOffset;
    canvas.save();
    canvas.translate(offset.x, offset.y);
    if (isDead) {
      // Sinks towards its feet as it fades.
      final feet = centre.y + type.hurtHeight / 2;
      canvas.translate(0, feet);
      canvas.scale(1, 1 - 0.5 * (_deathClock / deathTime).clamp(0.0, 1.0));
      canvas.translate(0, -feet);
    }
    super.render(canvas);
    canvas.restore();
  }

  /// The mark of the second phase: heat coming off it, behind the sprite.
  void _renderGlow(Canvas canvas, Vector2 centre) {
    final pulse = 0.5 + 0.5 * sin(_time * 6);
    final middle = Offset(centre.x, centre.y);
    _glow.color = enragedTint.withValues(alpha: 0.10 + 0.08 * pulse);
    canvas.drawCircle(middle, type.hurtHeight * (0.95 + 0.1 * pulse), _glow);
    _glow.color = enragedTint.withValues(alpha: 0.16 + 0.12 * pulse);
    canvas.drawCircle(middle, type.hurtHeight * 0.65, _glow);
  }
}
