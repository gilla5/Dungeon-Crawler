import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

/// The knight's sheets are all drawn facing right. Walking left mirrors them,
/// and the animations played once (attack, defend, jump, hurt, death) must be
/// mirrored the same way, or the hero turns round for as long as they last.
void main() {
  const oneShots = ['attack', 'defend', 'jump', 'hurt', 'death'];

  void start(String oneShot, HeroPlayer hero) {
    switch (oneShot) {
      case 'attack':
        hero.execAttack();
      case 'defend':
        hero.execDefend();
      case 'jump':
        hero.execJump();
      case 'hurt':
        hero.life.handleAttack(AttackOriginEnum.WORLD, 20, 'test');
      case 'death':
        hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    }
  }

  /// Walks the hero a few steps with the on-screen joystick and lets go, which
  /// leaves it standing facing the way it walked.
  Future<void> face(WidgetTester tester, {required bool left}) async {
    final stick = await tester.startGesture(const Offset(140, 460));
    await stick.moveBy(Offset(left ? -40 : 40, 0));
    await pumpFrames(tester, 5);
    await stick.up();
    await pumpFrames(tester, 2);
  }

  /// Whether the animation played once is drawn mirrored. Its sheet has to be
  /// decoded first, so this runs up to [frames] frames waiting for it.
  Future<bool> oneShotMirrored(
    WidgetTester tester,
    HeroPlayer hero,
    int frames,
  ) async {
    for (var i = 0; i < frames; i++) {
      if (hero.animation!.isFlipHorizontallyFastAnimation) return true;
      await runFrames(tester, 1);
    }
    return hero.animation!.isFlipHorizontallyFastAnimation;
  }

  // A level each. Once one animation has been mirrored, turning left sets the
  // flag read here at once, before the next animation has even been started,
  // so in a shared level only the first of them would be tested.
  for (final oneShot in oneShots) {
    testWidgets('the $oneShot animation is mirrored when the hero faces left', (
      tester,
    ) async {
      final hero = heroOf(await pumpGamePage(tester));
      await face(tester, left: true);
      expect(hero.animation!.isFlipHorizontally, isTrue);
      expect(hero.animation!.isFlipHorizontallyFastAnimation, isFalse);

      start(oneShot, hero);

      expect(await oneShotMirrored(tester, hero, 40), isTrue);
    });
  }

  testWidgets('no animation is mirrored when the hero faces right', (
    tester,
  ) async {
    final hero = heroOf(await pumpGamePage(tester));

    for (final oneShot in oneShots) {
      // Turning round ends the animation before this one.
      await face(tester, left: true);
      await face(tester, left: false);
      expect(hero.animation!.isFlipHorizontally, isFalse);

      start(oneShot, hero);

      expect(
        await oneShotMirrored(tester, hero, 20),
        isFalse,
        reason: 'the $oneShot animation was mirrored',
      );
    }
  });
}
