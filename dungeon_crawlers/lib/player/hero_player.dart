import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/services.dart';

import '../audio/game_audio.dart';
import '../effects/combat_feedback.dart';
import '../effects/slash_effect.dart';
import '../maps/dungeon_tile.dart';
import '../settings/game_settings.dart';
import 'hero_combat.dart';
import 'playable_character.dart';
import 'wall_contact.dart';

class HeroPlayer extends SimplePlayer with WithCollision {
  /// When the next blow may land and how long the guard stays up. Timers
  /// counted in [update], so they hold for every character and no walking
  /// or turning cuts them short.
  final HeroCombat _combat = HeroCombat();
  bool _isJumping = false;
  bool _isDead = false;

  HeroPlayer({
    required super.position,
    required this.character,
    this.tileSize = dungeonTileSize,
    double sensitivity = 1.0,
    this.onDeath,
    this.onLifeUpdate,
    this.weaponDamageBonus = 0,
    this.levelDamageBonus = 0,
    double maxLife = 100,
  }) : super(
         life: maxLife,
         size: Vector2(
           tileSize *
               _knightSizeInTiles *
               (character.textureWidth / _knightFrameWidth),
           tileSize *
               _knightSizeInTiles *
               (character.textureHeight / _knightFrameHeight),
         ),
         speed: tileSize * _tilesPerSecond * sensitivity,
         animation: SimpleDirectionAnimation(
           idleRight: _loadAnimation(
             character,
             character.idleAsset,
             frames: character.idleFrames,
             stepTime: 0.12,
           ),
           runRight: _loadMovement(character),
         ),
       ) {
    // Bonfire calls this before it subtracts the damage. The defend reduction
    // cannot be applied here as a heal, because a heal at full life is capped
    // away; it is only noted, and applied once the damage has been taken.
    life.onReceiveDamageListener((_, damage, id) {
      _defendedDamage = _combat.isDefending
          ? _combat.damageTaken(damage)
          : null;
      _hurtFlash = hurtFlashTime;
      // Guarded or not: a blow on a raised guard is still heard.
      gameSounds.play(Sfx.playerHurt);
      _playHurtAnimation();
    });

    // Fires after the damage is subtracted, so the HUD gets the new value.
    life.onRemoveLifeListener((removed) {
      _giveBackBlockedDamage(removed);
      onLifeUpdate?.call(life.value, life.max);
    });

    life.onDieListener(() {
      onLifeUpdate?.call(0, life.max);
      _playDeathAnimation();
    });

    // Everything solid stops the hero, except the seam between two wall
    // tiles: see [solidContact].
    collision.onBlockMovementListener((_, other) => solidContact(this, other));
  }

  final PlayableCharacter character;
  final double tileSize;
  final VoidCallback? onDeath;
  final void Function(double currentLife, double maxLife)? onLifeUpdate;

  /// Extra melee damage from the equipped weapon, set by the inventory.
  double weaponDamageBonus;

  /// Extra melee damage from the hero's level, set by whoever keeps the
  /// run's progress: at the start for the level the hero has, and by
  /// [levelUp] after that.
  double levelDamageBonus;

  double get attackDamage => HeroCombat.attackDamage(
    attackStat: character.attackStat,
    weaponBonus: weaponDamageBonus,
    levelBonus: levelDamageBonus,
  );

  /// How long the glow of a level gained stays on the hero, in seconds.
  /// Counted in [update], so it stops with the game.
  static const double levelUpGlowTime = 0.9;

  /// Time left of that glow.
  double _levelUpGlow = 0;

  /// Whether the glow of a level gained is on the hero now.
  bool get isShowingLevelUp => _levelUpGlow > 0;

  final Paint _levelUpRing = Paint()..style = PaintingStyle.stroke;

  /// The hero has gained a level: the most life it can have becomes
  /// [maxLife], each blow adds [damageBonus], and it glows for a moment.
  ///
  /// The life it has goes up by what the most went up by, and no more. A
  /// wounded hero is as wounded as it was, so a level gained in the middle
  /// of a fight is a help and not a way out of it; and one at full life is
  /// still at full life, which only raising the top of the bar would undo.
  ///
  /// A dead hero is left as it fell.
  void levelUp({required double maxLife, required double damageBonus}) {
    if (isDead) return;
    levelDamageBonus = damageBonus;
    final gained = maxLife - life.max;
    if (gained > 0) {
      final current = life.value;
      // Bonfire has no way to change the most life alone: this sets both,
      // and the next line puts the life back. Neither is a hit or a heal,
      // so the listeners for those stay quiet; the HUD is told below.
      life.initial(maxLife);
      life.update(current + gained, verifyDieOrRevive: false);
    }
    _levelUpGlow = levelUpGlowTime;
    gameSounds.play(Sfx.levelUp);
    onLifeUpdate?.call(life.value, life.max);
  }

  /// The Dark Knight's sprite is drawn this many tiles wide and tall, from a
  /// [_knightFrameWidth] by [_knightFrameHeight] frame. Every other
  /// character's frame is drawn at the same scale, so their art matches.
  static const _knightSizeInTiles = 3.5;
  static const _knightFrameWidth = 96.0;
  static const _knightFrameHeight = 84.0;

  /// How far the hero walks in a second, in tiles, at a joystick
  /// sensitivity of 1.
  static const _tilesPerSecond = 4.5;

  /// Side of the hero's collision square, in tiles. This is the size the Dark
  /// Knight has always had: 28% of its 3.5-tile sprite.
  static const _bodySizeInTiles = 0.98;

  /// What the hit being applied should cost while defending, or null when the
  /// player is not defending.
  double? _defendedDamage;

  /// Time left of the flash that shows a hit on a character with no hurt
  /// animation.
  double _hurtFlash = 0;

  /// Bonfire has already taken [removed] life for the whole hit. While
  /// defending, puts back the difference so only the reduced damage is lost.
  /// This runs before Bonfire checks for death, so a defended hit kills only
  /// if the reduced damage is enough.
  void _giveBackBlockedDamage(double removed) {
    final defended = _defendedDamage;
    _defendedDamage = null;
    if (defended == null) return;

    final lifeBeforeHit = life.value + removed;
    final lifeAfterDefendedHit = lifeBeforeHit > defended
        ? lifeBeforeHit - defended
        : 0.0;
    if (lifeAfterDefendedHit > life.value) {
      life.add(lifeAfterDefendedHit - life.value);
    }
  }

  /// Loads one of [character]'s sheets: [frames] frames side by side, each
  /// the size of the character's frame.
  static Future<SpriteAnimation> _loadAnimation(
    PlayableCharacter character,
    String path, {
    required int frames,
    required double stepTime,
  }) {
    return SpriteAnimation.load(
      path,
      SpriteAnimationData.sequenced(
        amount: frames,
        stepTime: stepTime,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
      ),
    );
  }

  /// The sheet the hero moves with: its run sheet, or a character with none
  /// moves with its walk sheet. Each is cut into its own number of frames.
  static Future<SpriteAnimation> _loadMovement(PlayableCharacter character) {
    final run = character.runAsset;
    return run == null
        ? _loadAnimation(
            character,
            character.walkAsset,
            frames: character.walkFrames,
            stepTime: 0.1,
          )
        : _loadAnimation(
            character,
            run,
            frames: character.runFrames,
            stepTime: 0.1,
          );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final sensitivity =
        GameSettingsController.instance.value.joystickSensitivity;
    speed = tileSize * _tilesPerSecond * sensitivity;
    _combat.tick(dt);
    if (_hurtFlash > 0) _hurtFlash -= dt;
    if (_levelUpGlow > 0) _levelUpGlow -= dt;
    _updateTint();
  }

  @override
  void render(Canvas canvas) {
    if (_levelUpGlow > 0 && !_isDead) _renderLevelUp(canvas);
    super.render(canvas);
  }

  /// A gold ring that spreads from the hero's feet and fades, under the
  /// sprite: with the wash in [_updateTint], what shows a level gained.
  void _renderLevelUp(Canvas canvas) {
    final along = (1 - _levelUpGlow / levelUpGlowTime).clamp(0.0, 1.0);
    _levelUpRing
      ..color = levelUpTint.withValues(alpha: 1 - along)
      ..strokeWidth = 1 + 3 * (1 - along);
    canvas.drawCircle(
      Offset(size.x / 2, size.y / 2 + tileSize * 0.4),
      tileSize * (0.5 + 1.1 * along),
      _levelUpRing,
    );
  }

  /// A raised guard shows as a wash of colour on every character, for
  /// exactly as long as it is up. The knight has a guard animation as well,
  /// but walking, turning or being hit ends that early while the guard
  /// holds, so it cannot be what tells the player they are covered.
  ///
  /// The characters drawn from idle-and-walk sheets have no art for being
  /// hit either, and flash instead. The knight's hurt animation does that.
  void _updateTint() {
    if (_isDead) {
      applyTint(paint, null);
    } else if (_hurtFlash > 0 && character.hurtAsset == null) {
      applyTint(paint, hurtTint);
    } else if (_combat.isDefending) {
      applyTint(paint, guardTint);
    } else if (_levelUpGlow > 0) {
      // Last of the three: being hit and being covered matter more.
      applyTint(
        paint,
        levelUpTint.withValues(alpha: 0.6 * _levelUpGlow / levelUpGlowTime),
      );
    } else {
      applyTint(paint, null);
    }
  }

  @override
  Future<void> onLoad() async {
    paint.filterQuality = FilterQuality.none;
    // Every character collides as the same square, centred on its sprite and
    // a little under one tile so that it fits a one-tile gap. It used to be a
    // fraction of the sprite frame, which gave the characters drawn in a
    // 100x100 frame a box wider than a tile and far larger than their art.
    final body = Vector2.all(tileSize * _bodySizeInTiles);
    add(RectangleHitbox(size: body, position: (size - body) / 2));
    return super.onLoad();
  }

  @override
  void onJoystickChangeDirectional(JoystickDirectionalEvent event) {
    // A dead hero cannot be steered. Moving would also cut the death
    // animation short, because a change of direction replaces it.
    if (_isDead) return;
    super.onJoystickChangeDirectional(event);
  }

  /// The action ids that strike, guard and jump. Bonfire's keyboard
  /// controller sends the key itself; the plain numbers are joystick
  /// action ids and key ids.
  static final Set<Object> _attackIds = {
    1,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.space.keyId,
  };
  static final Set<Object> _defendIds = {
    2,
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.keyF,
    LogicalKeyboardKey.keyF.keyId,
  };
  static final Set<Object> _jumpIds = {
    3,
    LogicalKeyboardKey.keyJ,
    LogicalKeyboardKey.keyJ.keyId,
  };

  @override
  void onJoystickAction(JoystickActionEvent event) {
    if (event.event != ActionEvent.DOWN) return;
    if (_attackIds.contains(event.id)) {
      execAttack();
    } else if (_defendIds.contains(event.id)) {
      execDefend();
    } else if (_jumpIds.contains(event.id)) {
      execJump();
    }
  }

  Future<void> execAttack() async {
    if (_isDead || !_combat.startAttack()) return;
    // Here, where the blow is certain, and before anything is waited for:
    // a blow refused by the cooldown makes no sound, and one that is not
    // refused sounds at the press.
    gameSounds.play(Sfx.swordSwing);

    final swing = character.attackAsset;
    if (swing != null) {
      final anim = await _loadAnimation(
        character,
        swing,
        frames: character.attackFrames,
        stepTime: 0.08,
      );
      // The hero may have died while the animation loaded, or left the game
      // with its level: the blow below needs a game to land in.
      if (_isDead || !isMounted) return;

      // useCompFlip, here and wherever an animation is played once: the
      // sheets are drawn facing right, and without it Bonfire draws them
      // unmirrored, so a hero facing left turns round to swing while the
      // blow lands behind it.
      animation?.playOnce(anim, useCompFlip: true);
    } else {
      // No swing to play: draw the arc of the blow instead.
      gameRef.add(
        SlashEffect(
          fighter: this,
          direction: direction.toRadians(),
          offset: tileSize * 0.6,
          reach: tileSize,
        ),
      );
    }

    attack.melee(
      damage: attackDamage,
      size: Vector2(width * 0.6, height * 0.6),
      // Bonfire's push moves the victim in one jump and checks for a wall
      // the wrong way round when pushing left or up. Enemies do their own
      // knockback.
      withPush: false,
      attackFrom: AttackOriginEnum.PLAYER_OR_ALLY,
    );
  }

  Future<void> execDefend() async {
    if (_isDead || !_combat.startDefend()) return;

    // The guard is up from this moment for [HeroCombat.defendWindow], and
    // the tint in [_updateTint] shows it for as long. The animation is extra,
    // for a character that has one.
    final guard = character.defendAsset;
    if (guard != null) {
      final anim = await _loadAnimation(
        character,
        guard,
        frames: character.defendFrames,
        stepTime: 0.1,
      );
      if (_isDead) return;

      animation?.playOnce(anim, useCompFlip: true);
    }
  }

  Future<void> execJump() async {
    if (_isJumping || _isDead) return;
    _isJumping = true;

    final jump = character.jumpAsset;
    if (jump != null) {
      final anim = await _loadAnimation(
        character,
        jump,
        frames: character.jumpFrames,
        stepTime: 0.09,
      );
      if (_isDead) {
        _isJumping = false;
        return;
      }

      animation?.playOnce(
        anim,
        useCompFlip: true,
        onFinish: () {
          _isJumping = false;
        },
      );
    } else {
      _isJumping = false;
    }
  }

  Future<void> _playHurtAnimation() async {
    if (_isDead) return;
    final hurt = character.hurtAsset;
    if (hurt != null) {
      final anim = await _loadAnimation(
        character,
        hurt,
        frames: character.hurtFrames,
        stepTime: 0.08,
      );
      // Must not replace the death animation of a hit that killed.
      if (_isDead) return;
      animation?.playOnce(anim, useCompFlip: true);
    }
  }

  Future<void> _playDeathAnimation() async {
    if (_isDead) return;
    _isDead = true;
    // Forget the direction being held and stop where the hero fell.
    idle();
    stop();

    final death = character.deathAsset;
    if (death != null) {
      final anim = await _loadAnimation(
        character,
        death,
        frames: character.deathFrames,
        stepTime: 0.1,
      );

      animation?.playOnce(
        anim,
        useCompFlip: true,
        onFinish: () {
          onDeath?.call();
        },
      );
    } else {
      onDeath?.call();
    }
  }
}
