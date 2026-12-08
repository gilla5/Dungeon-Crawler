import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/services.dart';

import '../effects/combat_feedback.dart';
import '../effects/slash_effect.dart';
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
    this.tileSize = 24,
    double sensitivity = 1.0,
    this.onDeath,
    this.onLifeUpdate,
    this.weaponDamageBonus = 0,
  }) : super(
         size: Vector2(
           tileSize * 3.5 * (character.textureWidth / 96.0),
           tileSize * 3.5 * (character.textureHeight / 84.0),
         ),
         speed: tileSize * 4.5 * sensitivity,
         animation: SimpleDirectionAnimation(
           idleRight: _loadAnimation(
             character.idleAsset,
             amount: character.idleFrames,
             textureSize: Vector2(
               character.textureWidth.toDouble(),
               character.textureHeight.toDouble(),
             ),
             stepTime: 0.12,
           ),
           runRight: _loadAnimation(
             character.runAsset ?? character.walkAsset,
             amount: character.runFrames,
             textureSize: Vector2(
               character.textureWidth.toDouble(),
               character.textureHeight.toDouble(),
             ),
             stepTime: 0.1,
           ),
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

  double get attackDamage => HeroCombat.attackDamage(
    attackStat: character.attackStat,
    weaponBonus: weaponDamageBonus,
  );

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

  static Future<SpriteAnimation> _loadAnimation(
    String path, {
    required int amount,
    required Vector2 textureSize,
    double stepTime = 0.1,
  }) {
    return SpriteAnimation.load(
      path,
      SpriteAnimationData.sequenced(
        amount: amount,
        stepTime: stepTime,
        textureSize: textureSize,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final sensitivity = GameSettingsController.instance.value.joystickSensitivity;
    speed = tileSize * 4.5 * sensitivity;
    _combat.tick(dt);
    if (_hurtFlash > 0) _hurtFlash -= dt;
    _updateTint();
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

  @override
  void onJoystickAction(JoystickActionEvent event) {
    if (event.event == ActionEvent.DOWN) {
      if (event.id == 1 ||
          event.id == LogicalKeyboardKey.space ||
          event.id == LogicalKeyboardKey.space.keyId) {
        execAttack();
      } else if (event.id == 2 ||
          event.id == LogicalKeyboardKey.shift ||
          event.id == LogicalKeyboardKey.shiftLeft ||
          event.id == LogicalKeyboardKey.shiftRight ||
          event.id == LogicalKeyboardKey.keyF ||
          event.id == LogicalKeyboardKey.keyF.keyId) {
        execDefend();
      } else if (event.id == 3 ||
          event.id == LogicalKeyboardKey.keyJ ||
          event.id == LogicalKeyboardKey.keyJ.keyId) {
        execJump();
      }
    }
  }

  Future<void> execAttack() async {
    if (_isDead || !_combat.startAttack()) return;

    if (character.attackAsset != null) {
      final anim = await _loadAnimation(
        character.attackAsset!,
        amount: character.attackFrames,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
        stepTime: 0.08,
      );
      // The hero may have died while the animation loaded.
      if (_isDead) return;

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
    if (character.defendAsset != null) {
      final anim = await _loadAnimation(
        character.defendAsset!,
        amount: character.defendFrames,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
        stepTime: 0.1,
      );
      if (_isDead) return;

      animation?.playOnce(anim, useCompFlip: true);
    }
  }

  Future<void> execJump() async {
    if (_isJumping || _isDead) return;
    _isJumping = true;

    if (character.jumpAsset != null) {
      final anim = await _loadAnimation(
        character.jumpAsset!,
        amount: character.jumpFrames,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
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
    if (character.hurtAsset != null) {
      final anim = await _loadAnimation(
        character.hurtAsset!,
        amount: character.hurtFrames,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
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

    if (character.deathAsset != null) {
      final anim = await _loadAnimation(
        character.deathAsset!,
        amount: character.deathFrames,
        textureSize: Vector2(
          character.textureWidth.toDouble(),
          character.textureHeight.toDouble(),
        ),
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
