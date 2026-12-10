import 'dart:math';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/painting.dart';

import '../audio/game_audio.dart';
import '../effects/combat_feedback.dart';
import '../effects/slash_effect.dart';
import '../inventory/inventory.dart';
import '../maps/dungeon_tile.dart';
import '../objects/item_pickup.dart';
import '../player/wall_contact.dart';
import 'enemy_brain.dart';
import 'enemy_type.dart';
import 'potion_drop.dart';

/// An enemy in a dungeon: it stands until the hero comes close, chases in a
/// straight line, and strikes after a warning the player can read.
///
/// What it does is decided by its [brain], which knows nothing of the
/// engine. This class is the body: every frame it tells the brain how far
/// the hero is and whether the enemy may act, then walks, hits and draws as
/// the brain's state says.
///
/// The sheets it is drawn from have only an idle and a walk, so the rest is
/// shown in code: a red wash and a lean back for the wind-up, a lunge and an
/// arc for the strike, a white flash when hit, a fade when it dies.
class DungeonEnemy extends SimpleEnemy with WithCollision {
  /// [bodyCentre] is where the middle of its collision box goes, in world
  /// pixels: the middle of a floor tile, for one placed on the map.
  DungeonEnemy({
    required this.type,
    required Vector2 bodyCentre,
    this.tileSize = dungeonTileSize,
    this.onDefeated,
    this.onPickup,
    Random? random,
  }) : brain = EnemyBrain(type),
       _random = random ?? Random(),
       super(
         position: bodyCentre - _bodyCentreIn(spriteSize(type, tileSize)),
         size: spriteSize(type, tileSize),
         life: type.maxLife,
         speed: type.speed,
         animation: SimpleDirectionAnimation(
           idleRight: loadSheet(type.idleAsset, frames: 6, stepTime: 0.12),
           runRight: loadSheet(type.walkAsset, frames: 8, stepTime: 0.1),
         ),
       ) {
    life.onReceiveDamageListener(_onHit);
    life.onDieListener(_onDie);
    collision.onBlockMovementListener(_isBlockedBy);
  }

  final EnemyType type;
  final double tileSize;

  /// Called once, as the enemy dies, with what kind it was.
  final void Function(EnemyType type)? onDefeated;

  /// Given to the potion this enemy may leave behind, so picking it up
  /// reaches whoever keeps the inventory. An enemy without it drops nothing.
  final void Function(GameItem item)? onPickup;

  /// The decisions. Public so a test can read what the enemy is doing.
  final EnemyBrain brain;

  /// Rolls for the potion drop.
  final Random _random;

  /// How long the fade of a dead enemy lasts before it is removed.
  static const double deathTime = 0.35;

  /// How long a blow from the hero shoves the enemy for. The distance is the
  /// type's [EnemyType.knockback].
  static const double knockbackTime = 0.1;

  /// No hero's blow comes from further than this from the box it lands on,
  /// in world pixels. The blow is a box 0.6 of the hero's sprite, 60 pixels
  /// at its longest, turned to face the way the hero does, with its middle
  /// 23.5 pixels from the middle of the hero: that and half its diagonal
  /// are 63.4.
  static const double heroReach = 64;

  /// How far the enemy leans away from the hero by the end of its wind-up.
  static const double _rearBack = 4;

  /// The collision box as fractions of the sprite box: shoulders to shadow,
  /// the same either side of the middle because the sprite is mirrored to
  /// face left. It leaves out weapons, horns and tails.
  static const _bodyLeft = 0.41;
  static const _bodyTop = 0.43;
  static const _bodyWidth = 0.18;
  static const _bodyHeight = 0.16;

  /// Unit vector from the enemy to where the hero stood as the wind-up
  /// began. The lean and the lunge follow it, so a hero who moves away sees
  /// the strike go where they were.
  Vector2 _aim = Vector2(1, 0);

  double _hurtFlash = 0;
  double _knockLeft = 0;
  Vector2 _knock = Vector2.zero();
  double _deathClock = 0;

  final Paint _barBack = Paint()..color = const Color(0xCC1C1510);
  final Paint _barFill = Paint()..color = const Color(0xFFE53935);

  /// The sprite box of an enemy of [type]. It is the playable characters'
  /// formula, so a hostile orc is drawn like the orc the player can pick,
  /// times the type's scale.
  static Vector2 spriteSize(EnemyType type, double tileSize) {
    return Vector2(
      tileSize * 3.5 * (100 / 96.0),
      tileSize * 3.5 * (100 / 84.0),
    )..scale(type.scale);
  }

  static Vector2 _bodyCentreIn(Vector2 size) {
    return Vector2(
      size.x * (_bodyLeft + _bodyWidth / 2),
      size.y * (_bodyTop + _bodyHeight / 2),
    );
  }

  /// Loads one of the sheets enemies and bosses are drawn from: a row of
  /// 100x100 frames, at [path] under `assets/images/`.
  static Future<SpriteAnimation> loadSheet(
    String path, {
    required int frames,
    required double stepTime,
  }) {
    return SpriteAnimation.load(
      path,
      SpriteAnimationData.sequenced(
        amount: frames,
        stepTime: stepTime,
        textureSize: Vector2.all(100),
      ),
    );
  }

  /// The middle of the collision box, in world pixels.
  Vector2 get bodyCentre => rectCollision.center.toVector2();

  /// How far the sprite is drawn from where the body really is: leaning
  /// back through the wind-up, thrown forward and back in the strike. Only
  /// the drawing moves. Moving the body would shove the hero and could
  /// carry the enemy into a wall.
  Vector2 get lungeOffset {
    switch (brain.state) {
      case EnemyState.windUp:
        return _aim * (-_rearBack * brain.windUpProgress);
      case EnemyState.strike:
        return _aim * (EnemyType.lungeDistance * lungeAt(brain.strikeProgress));
      case EnemyState.idle:
      case EnemyState.chase:
      case EnemyState.recover:
      case EnemyState.dead:
        return Vector2.zero();
    }
  }

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    // A hitbox can only be added once the enemy is in a game.
    add(
      RectangleHitbox(
        position: Vector2(size.x * _bodyLeft, size.y * _bodyTop),
        size: Vector2(size.x * _bodyWidth, size.y * _bodyHeight),
      ),
    );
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
    if (_hurtFlash > 0) _hurtFlash -= dt;

    final hero = gameRef.player;
    final toHero = hero == null
        ? Vector2.zero()
        : hero.rectCollision.center.toVector2() - bodyCentre;
    final distance = toHero.length;
    final awake =
        hero != null &&
        !hero.isDead &&
        (_isOnScreen || _isInReachOf(hero.rectCollision.center));

    final before = brain.state;
    final struck = brain.tick(dt, distance: distance, awake: awake);
    if (brain.state != before) _onStateChanged(toHero, distance);
    if (struck) {
      hero?.life.handleAttack(AttackOriginEnum.ENEMY, type.damage, type.name);
    }

    if (!awake) {
      _halt();
    } else if (_knockLeft > 0) {
      _knockLeft -= dt;
      // Bonfire turns a body to face the way it moves, and a shove moves it
      // away from the hero. The enemy keeps looking the way it was, or it
      // would turn its back and stand like that until it next walks.
      final facing = hDirection;
      velocity = _knock.clone();
      hDirection = facing;
      if (direction.isHorizontal) direction = facing;
    } else if (brain.wantsToMove && distance > 0) {
      // Straight at the hero. Bonfire takes out whatever part of this points
      // into a wall, so the enemy slides along it.
      velocity = toHero / distance * speed;
    } else {
      _halt();
    }

    _updateTint();
  }

  /// The map only has walls around what the camera shows, so an enemy that
  /// moved while off screen would walk through them. It does nothing there.
  bool get _isOnScreen {
    return gameRef.camera.visibleWorldRect.overlaps(rectCollision);
  }

  /// Whether a hero whose body is centred on [heroAt] is near enough to
  /// hit the enemy. Such an enemy is awake whether it is on screen or not.
  ///
  /// It can be off screen and in reach: zoomed in on a tall, narrow window
  /// the screen can show less than a blow's length either side of the
  /// hero, and the camera
  /// trails behind a hero on the move. An enemy that slept through that
  /// could be killed without lifting a hand. The walls are there for it to
  /// move among, as they are for the boss.
  bool _isInReachOf(Offset heroAt) {
    return rectAttackable().inflate(heroReach).contains(heroAt);
  }

  void _halt() {
    _knockLeft = 0;
    if (!velocity.isZero()) stop();
  }

  void _onStateChanged(Vector2 toHero, double distance) {
    switch (brain.state) {
      case EnemyState.windUp:
        if (distance > 0) _aim = toHero / distance;
        _face(left: _aim.x < 0);
      case EnemyState.strike:
        gameRef.add(
          SlashEffect(
            fighter: this,
            direction: atan2(_aim.y, _aim.x),
            offset: type.reach * 0.4,
            reach: type.reach * 0.6,
            color: const Color(0xFFFF8A80),
          ),
        );
      case EnemyState.idle:
      case EnemyState.chase:
      case EnemyState.recover:
      case EnemyState.dead:
        break;
    }
  }

  /// Turns a standing enemy to face the hero. Bonfire only turns a sprite
  /// once it has walked for a few frames. The direction may already be
  /// right when the picture is not: one step towards a hero who has come
  /// round behind it sets the first and not the second.
  void _face({required bool left}) {
    final wanted = left ? Direction.left : Direction.right;
    direction = wanted;
    hDirection = wanted;
    directionAnimation.playIdleAnimation();
  }

  void _updateTint() {
    if (_hurtFlash > 0) {
      applyTint(paint, hurtTint);
    } else if (brain.state == EnemyState.windUp) {
      applyTint(paint, windUpTintAt(brain.windUpProgress));
    } else {
      applyTint(paint, null);
    }
  }

  void _onHit(AttackOriginEnum attacker, double damage, dynamic id) {
    _hurtFlash = hurtFlashTime;
    // The sound of the hero's blow landing. One swing that lands on three
    // enemies asks for it three times, and is heard once.
    if (attacker == AttackOriginEnum.PLAYER_OR_ALLY) gameSounds.play(Sfx.hit);
    util.showDamage(
      damage,
      config: const TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.bold,
        color: Color(0xFFFFFFFF),
      ),
    );
    brain.provoke();

    final hero = hasGameRef ? gameRef.player : null;
    if (hero == null || type.knockback <= 0 || !brain.canBeKnockedBack) return;
    final away = bodyCentre - hero.rectCollision.center.toVector2();
    if (away.isZero()) return;
    // Done as a short burst of speed, not a jump, so that a wall stops it.
    _knock = away.normalized() * (type.knockback / knockbackTime);
    _knockLeft = knockbackTime;
  }

  void _onDie() {
    brain.die();
    _halt();
    applyTint(paint, null);
    gameSounds.play(Sfx.enemyDeath);
    onDefeated?.call(type);

    final onPickup = this.onPickup;
    if (onPickup == null || !hasGameRef) return;
    if (!dropsPotion(type.potionDropChance, _random)) return;
    gameRef.add(
      ItemPickup(
        position: bodyCentre - Vector2.all(tileSize / 2),
        item: healthPotion,
        onPickup: onPickup,
      ),
    );
  }

  void _fadeAway(double dt) {
    _deathClock += dt;
    opacity = (1 - _deathClock / deathTime).clamp(0.0, 1.0);
    if (_deathClock >= deathTime && !isRemoving) removeFromParent();
  }

  /// A dead enemy is in the world until it has faded, and must not be in
  /// anyone's way meanwhile. Bonfire asks both bodies of a collision, so
  /// saying no here lets the hero through as well.
  bool _isBlockedBy(Set<Vector2> intersectionPoints, GameComponent other) {
    if (isDead) return false;
    return solidContact(this, other);
  }

  @override
  void render(Canvas canvas) {
    final offset = lungeOffset;
    canvas.save();
    canvas.translate(offset.x, offset.y);
    if (isDead) {
      // Sinks towards its feet as it fades.
      final feet = size.y * (_bodyTop + _bodyHeight);
      canvas.translate(0, feet);
      canvas.scale(1, 1 - 0.4 * (_deathClock / deathTime).clamp(0.0, 1.0));
      canvas.translate(0, -feet);
    }
    super.render(canvas);
    canvas.restore();
    _renderLifeBar(canvas);
  }

  /// A small bar over the head, so the player can see how much more the
  /// enemy will take. It is there from the start, full, because it is also
  /// what marks an enemy as one: a Vault Sentry is otherwise the very
  /// picture of the Soldier the player may be playing. The hero has none;
  /// its life is on the screen's own bar.
  void _renderLifeBar(Canvas canvas) {
    if (isDead) return;
    const width = 20.0;
    const height = 3.0;
    final left = (size.x - width) / 2;
    // The sprite box is mostly empty: heads top out about 38% of the way
    // down it.
    final top = size.y * 0.35 - height;
    canvas.drawRect(
      Rect.fromLTWH(left - 1, top - 1, width + 2, height + 2),
      _barBack,
    );
    canvas.drawRect(
      Rect.fromLTWH(left, top, width * (life.value / life.max), height),
      _barFill,
    );
  }
}
