import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/hud/controls_hint.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  Iterable<DamageHitbox> meleeHits(BonfireGame game) {
    return game.world.children.whereType<DamageHitbox>();
  }

  /// Runs [frames] frames and reports whether a melee hit was in the world
  /// during any of them. The swing's sheet has to be decoded before the blow
  /// lands, which takes real time.
  Future<bool> meleeHitSeen(
    WidgetTester tester,
    BonfireGame game,
    int frames,
  ) async {
    var seen = false;
    for (var i = 0; i < frames; i++) {
      await runFrames(tester, 1);
      seen = seen || meleeHits(game).isNotEmpty;
    }
    return seen;
  }

  /// What a hit of 20 costs the hero: 20, or 10 while defending.
  double costOfHit(HeroPlayer hero) {
    final before = hero.life.value;
    hero.life.handleAttack(AttackOriginEnum.WORLD, 20, 'test');
    return before - hero.life.value;
  }

  testWidgets('the action buttons come and go with the joystick', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    expect(touchButton('Attack'), findsOneWidget);
    expect(touchButton('Defend'), findsOneWidget);
    expect(find.text(touchControlsHint), findsOneWidget);
    expect(find.text(keyboardControlsHint), findsNothing);

    settings.update(settings.value.copyWith(showVirtualJoystick: false));
    await runFrames(tester);
    expect(touchButton('Attack'), findsNothing);
    expect(touchButton('Defend'), findsNothing);
    expect(find.text(keyboardControlsHint), findsOneWidget);
    expect(find.text(touchControlsHint), findsNothing);

    settings.update(settings.value.copyWith(showVirtualJoystick: true));
    await runFrames(tester);
    expect(touchButton('Attack'), findsOneWidget);
    expect(touchButton('Defend'), findsOneWidget);
    expect(find.text(touchControlsHint), findsOneWidget);

    expect(currentGame(tester), same(game), reason: 'the level was restarted');
    // The buttons are not a second Bonfire joystick.
    expect(game.queryHud<Joystick>().where((j) => !j.isRemoving), hasLength(1));
  });

  testWidgets('the attack button makes the hero strike', (tester) async {
    final game = await pumpGamePage(tester);
    expect(await meleeHitSeen(tester, game, 5), isFalse);

    await tester.tap(touchButton('Attack'));

    expect(await meleeHitSeen(tester, game, 40), isTrue);
  });

  testWidgets('the defend button halves the next hit', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    expect(costOfHit(hero), 20);

    await tester.tap(touchButton('Defend'));

    expect(costOfHit(hero), 10);
  });

  testWidgets('the hero can attack while a finger holds the joystick', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    // Bonfire draws the joystick 100 px in from the bottom left corner and
    // 80 px wide, so on the 800x600 test screen its middle is at (140, 460).
    final stick = await tester.startGesture(const Offset(140, 460));
    await stick.moveBy(const Offset(40, 0));
    final start = hero.position.x;
    await pumpFrames(tester, 5);
    expect(hero.position.x, greaterThan(start), reason: 'the stick is held');

    // A second finger, while the first is still down.
    await tester.tap(touchButton('Attack'));

    final afterTap = hero.position.x;
    await pumpFrames(tester, 3);
    expect(
      hero.position.x,
      greaterThan(afterTap),
      reason: 'the tap let go of the joystick',
    );
    expect(await meleeHitSeen(tester, game, 40), isTrue);

    await stick.up();
  });

  testWidgets('a strike made while walking left is drawn facing left', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    final stick = await tester.startGesture(const Offset(140, 460));
    await stick.moveBy(const Offset(-40, 0));
    final start = hero.position.x;
    await pumpFrames(tester, 5);
    expect(hero.position.x, lessThan(start), reason: 'the stick is held');

    await tester.tap(touchButton('Attack'));

    // The blow lands to the left of the hero, so the swing must be drawn
    // mirrored, as the walk is: the knight is drawn facing right.
    double? blowAt;
    for (var i = 0; i < 40 && blowAt == null; i++) {
      await runFrames(tester, 1);
      blowAt = meleeHits(game).firstOrNull?.position.x;
    }
    expect(blowAt, isNotNull, reason: 'the hero did not strike');
    expect(blowAt, lessThan(hero.center.x));
    expect(hero.animation!.isFlipHorizontallyFastAnimation, isTrue);

    await stick.up();
  });

  testWidgets('the buttons do nothing while the level is still loading', (
    tester,
  ) async {
    // There is no hero to command yet. The taps must not throw, and must
    // not be saved up for the hero that is about to appear.
    final game = await pumpGamePage(
      tester,
      whileLoading: () async {
        await tester.tap(touchButton('Attack'));
        await tester.tap(touchButton('Defend'));
      },
    );

    expect(tester.takeException(), isNull);
    expect(costOfHit(heroOf(game)), 20);
  });

  testWidgets('the buttons do nothing for a dead hero', (tester) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    hero.life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    expect(hero.isDead, isTrue);

    // The death animation is playing; YOU DIED is not up yet.
    await tester.tap(touchButton('Attack'));
    await tester.tap(touchButton('Defend'));

    expect(await meleeHitSeen(tester, game, 40), isFalse);
    expect(find.text('YOU DIED'), findsNothing);
  });

  testWidgets('the buttons do nothing while the game is paused', (
    tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);

    // Pausing the engine does not stop touches. A dialog over the game does,
    // but the buttons must not rely on one being there.
    game.pauseEngine();
    await tester.tap(touchButton('Attack'));
    await tester.tap(touchButton('Defend'));
    // Checked at once: a defend that did start would be over, unseen, after
    // the frames run below to look for a blow.
    expect(costOfHit(hero), 20);
    game.resumeEngine();

    expect(await meleeHitSeen(tester, game, 40), isFalse);
  });

  testWidgets('the buttons cannot be reached through a dialog', (tester) async {
    final game = await pumpGamePage(tester);
    final attack = tester.getCenter(touchButton('Attack'));
    final defend = tester.getCenter(touchButton('Defend'));
    var struck = false;

    for (final button in [attack, defend]) {
      await tester.tap(find.byTooltip('Game Settings'));
      await runFrames(tester, 20);
      expect(find.byType(SettingsDialog), findsOneWidget);

      // The button is beside the settings, under the barrier around them.
      await tester.tapAt(button);
      // Checked at once, before a defend that did start could run out.
      expect(costOfHit(heroOf(game)), 20);
      struck = struck || await meleeHitSeen(tester, game, 20);

      // The tap closed the settings, and that is all it did.
      expect(find.byType(SettingsDialog), findsNothing);
      expect(game.paused, isFalse);
    }

    expect(currentGame(tester), same(game));
    expect(struck || await meleeHitSeen(tester, game, 20), isFalse);
  });

  for (final screen in const [Size(360, 640), Size(640, 360)]) {
    testWidgets('on a ${screen.width.toInt()}x${screen.height.toInt()} screen '
        'the buttons overlap nothing else', (tester) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpGamePage(tester);

      Rect boxAround(IconData icon) {
        return tester.getRect(
          find
              .ancestor(of: find.byIcon(icon), matching: find.byType(Container))
              .first,
        );
      }

      final attack = tester.getRect(touchButton('Attack'));
      final defend = tester.getRect(touchButton('Defend'));
      final others = {
        'the hints pill': boxAround(Icons.lightbulb_outline_rounded),
        'the health panel': boxAround(Icons.favorite_rounded),
        'the inventory button': tester.getRect(find.byTooltip('Inventory')),
        'the level name': tester.getRect(find.text('The Molten Depths')),
        // Bonfire's joystick: an 80 px circle 100 px in from the bottom left
        // corner, which takes touches up to 50 px outside itself.
        'the joystick': Rect.fromCircle(
          center: Offset(140, screen.height - 140),
          radius: 40,
        ).inflate(50),
      };

      final whole = Offset.zero & screen;
      for (final button in [attack, defend]) {
        expect(whole.contains(button.topLeft), isTrue);
        expect(whole.contains(button.bottomRight), isTrue);
        for (final other in others.entries) {
          expect(
            button.overlaps(other.value),
            isFalse,
            reason: 'a button at $button covers ${other.key} at ${other.value}',
          );
        }
      }
      expect(attack.overlaps(defend), isFalse);
    });
  }
}
