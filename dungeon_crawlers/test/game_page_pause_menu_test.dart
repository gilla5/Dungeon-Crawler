import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/hud/fps_counter.dart';
import 'package:dungeon_crawlers/hud/pause_menu.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  final settings = GameSettingsController.instance;
  tearDown(settings.resetToDefaults);

  final menu = find.byType(PauseMenu);

  /// Presses the pause button and runs the app until the menu is up.
  Future<void> pause(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Pause'));
    await runFrames(tester, 20);
    expect(menu, findsOneWidget);
  }

  /// Presses RESUME and runs the app until the menu has gone.
  Future<void> resume(WidgetTester tester) async {
    await tester.tap(find.text('RESUME'));
    await runFrames(tester, 20);
    expect(menu, findsNothing);
  }

  /// What the pause button does when pressed, for when it cannot be
  /// touched: something is over it.
  VoidCallback pauseButton(WidgetTester tester) {
    return tester
        .widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.pause_rounded),
        )
        .onPressed!;
  }

  /// Sends the app to the background and brings it back, through the
  /// states a phone goes through.
  Future<void> leaveApp(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
  }

  /// The state of the app outlives a test. One that fails while the app is
  /// in the background must not leave it there for the next.
  void comeBackWhenDone(WidgetTester tester) {
    addTearDown(() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
  }

  /// A game with the hero walking right and an enemy coming after it, so
  /// that a game that is running shows it in both.
  Future<(BonfireGame, HeroPlayer, DungeonEnemy)> gameOnTheMove(
    WidgetTester tester,
  ) async {
    final game = await pumpGamePage(tester);
    final hero = heroOf(game);
    final enemy = await addEnemy(tester, game, offset: Vector2(-100, 0));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.keyD));
    final heroAt = hero.position.clone();
    final enemyAt = enemy.position.clone();
    await pumpFrames(tester, 10);
    expect(hero.position.x, greaterThan(heroAt.x), reason: 'D is held');
    expect(enemy.position.x, greaterThan(enemyAt.x), reason: 'it gives chase');
    return (game, hero, enemy);
  }

  /// Runs [frames] frames and reports whether a melee hit was in the world
  /// during any of them.
  Future<bool> meleeHitSeen(
    WidgetTester tester,
    BonfireGame game,
    int frames,
  ) async {
    var seen = false;
    for (var i = 0; i < frames; i++) {
      await runFrames(tester, 1);
      seen =
          seen || game.world.children.whereType<DamageHitbox>().isNotEmpty;
    }
    return seen;
  }

  /// What a hit of 20 costs the hero: 20, or 10 while defending.
  double costOfHit(HeroPlayer hero) {
    final before = hero.life.value;
    hero.life.handleAttack(AttackOriginEnum.WORLD, 20, 'test');
    return before - hero.life.value;
  }

  group('the pause button', () {
    testWidgets('opens PAUSED with RESUME, SETTINGS and QUIT TO MENU, and '
        'stops the game: neither the hero nor an enemy moves', (tester) async {
      final (game, hero, enemy) = await gameOnTheMove(tester);
      expect(game.paused, isFalse);

      await pause(tester);

      expect(find.text('PAUSED'), findsOneWidget);
      expect(find.text('RESUME'), findsOneWidget);
      expect(find.text('SETTINGS'), findsOneWidget);
      expect(find.text('QUIT TO MENU'), findsOneWidget);
      expect(game.paused, isTrue);

      final heroAt = hero.position.clone();
      final enemyAt = enemy.position.clone();
      final enemyState = enemy.brain.state;
      await runFrames(tester, 60);
      expect(hero.position, heroAt);
      expect(enemy.position, enemyAt);
      expect(enemy.brain.state, enemyState);
      expect(hero.life.value, 100);
    });

    testWidgets('RESUME closes the menu and the game goes on', (tester) async {
      final (game, _, enemy) = await gameOnTheMove(tester);
      await pause(tester);
      final enemyAt = enemy.position.clone();

      await resume(tester);

      expect(game.paused, isFalse);
      expect(currentGame(tester), same(game), reason: 'the level restarted');
      await pumpFrames(tester, 10);
      expect(enemy.position, isNot(enemyAt));
    });

    testWidgets('RESUME pressed twice closes the menu and nothing more', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      await pause(tester);
      final resumeMenu = tester.widget<PauseMenu>(menu).onResume;

      // The second before the app has drawn the first.
      resumeMenu();
      resumeMenu();
      await runFrames(tester, 20);

      expect(menu, findsNothing);
      expect(find.byType(GamePage), findsOneWidget);
      expect(currentGame(tester), same(game));
      expect(game.paused, isFalse);
    });

    testWidgets('a touch outside the menu does not close it', (tester) async {
      final game = await pumpGamePage(tester);
      await pause(tester);

      await tester.tapAt(const Offset(10, 300));
      await runFrames(tester, 20);

      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);
    });

    testWidgets('SETTINGS opens the settings over the menu, and closing '
        'them comes back to the menu with the game still paused', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      await pause(tester);

      await tester.tap(find.text('SETTINGS'));
      await runFrames(tester, 20);
      expect(find.byType(SettingsDialog), findsOneWidget);
      expect(game.paused, isTrue);

      await tester.tap(find.byIcon(Icons.close));
      await runFrames(tester, 20);
      expect(find.byType(SettingsDialog), findsNothing);
      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);

      // And saving them is no different.
      await tester.tap(find.text('SETTINGS'));
      await runFrames(tester, 20);
      await tester.tap(find.text('SAVE & CLOSE'));
      await runFrames(tester, 20);
      expect(find.byType(SettingsDialog), findsNothing);
      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);

      await resume(tester);
      expect(game.paused, isFalse);
    });

    testWidgets('QUIT TO MENU asks first; CANCEL comes back to the menu, '
        'and LEAVE goes to the start screen with the run saved as the '
        'dungeon was entered', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(tester, saveStore: store);
      const asEntered = RunSave(heroId: 'dark_knight', dungeonIndex: 1);
      await pause(tester);

      await tester.tap(find.text('QUIT TO MENU'));
      await runFrames(tester, 20);
      expect(find.text('Leave dungeon?'), findsOneWidget);
      expect(game.paused, isTrue);

      await tester.tap(find.text('CANCEL'));
      await runFrames(tester, 20);
      expect(find.text('Leave dungeon?'), findsNothing);
      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);
      expect(find.byType(GamePage), findsOneWidget);

      await tester.tap(find.text('QUIT TO MENU'));
      await runFrames(tester, 20);
      await tester.tap(find.text('LEAVE'));
      await pumpFrames(tester, 40);

      expect(find.byType(GamePage), findsNothing);
      expect(menu, findsNothing);
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(savedRunIn(store), asEntered);
      expect(tester.takeException(), isNull);
    });
  });

  group('the system back button', () {
    testWidgets('opens the pause menu and does not leave the dungeon; a '
        'second press closes the menu and the game goes on', (tester) async {
      final (game, hero, enemy) = await gameOnTheMove(tester);

      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
      expect(find.byType(GamePage), findsOneWidget);
      expect(game.paused, isTrue);
      final heroAt = hero.position.clone();
      final enemyAt = enemy.position.clone();
      await runFrames(tester, 30);
      expect(hero.position, heroAt);
      expect(enemy.position, enemyAt);

      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(menu, findsNothing);
      expect(find.byType(GamePage), findsOneWidget);
      expect(currentGame(tester), same(game));
      expect(game.paused, isFalse);

      // And a third opens it again.
      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
    });

    testWidgets('closes the settings opened from the menu, then the menu', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      await pause(tester);
      await tester.tap(find.text('SETTINGS'));
      await runFrames(tester, 20);

      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(find.byType(SettingsDialog), findsNothing);
      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);

      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(menu, findsNothing);
      expect(game.paused, isFalse);
    });

    testWidgets('closes a dialog that is open, and opens no menu behind '
        'it', (tester) async {
      final game = await pumpGamePage(tester);
      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);
      expect(game.paused, isTrue);

      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);

      expect(find.text('CLOSE'), findsNothing);
      expect(menu, findsNothing);
      expect(game.paused, isFalse);
    });
  });

  group('Escape', () {
    testWidgets('opens the pause menu, closes it, and opens it again', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
      expect(game.paused, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await runFrames(tester, 20);
      expect(menu, findsNothing);
      expect(game.paused, isFalse);

      // The game has the keyboard back.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
    });

    testWidgets('leaves the keyboard moving the hero as before', (
      tester,
    ) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final start = hero.position.x;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyD);
      await pumpFrames(tester, 10);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);

      expect(hero.position.x, greaterThan(start));
    });
  });

  group('while the menu is open', () {
    testWidgets('the hero takes no orders, from the touch buttons or the '
        'keyboard', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      final attack = tester.getCenter(touchButton('Attack'));
      final defend = tester.getCenter(touchButton('Defend'));
      await pause(tester);

      await tester.tapAt(attack);
      await tester.tapAt(defend);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pump();

      expect(menu, findsOneWidget);
      // Checked at once: a guard that did go up would be down again, unseen,
      // after the frames run below to look for a blow.
      expect(costOfHit(hero), 20);
      final heroAt = hero.position.clone();
      await resume(tester);
      expect(await meleeHitSeen(tester, game, 40), isFalse);
      expect(hero.position, heroAt);
    });

    testWidgets('a key let go of does not leave the hero walking after '
        'RESUME', (tester) async {
      final (_, hero, _) = await gameOnTheMove(tester);
      await pause(tester);

      // The menu has the keyboard, so the game does not hear this.
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyD);
      await resume(tester);

      final heroAt = hero.position.clone();
      await pumpFrames(tester, 30);
      expect(hero.position, heroAt);
    });

    testWidgets('a key still held walks the hero on after RESUME, as soon '
        'as the keyboard says it is held', (tester) async {
      final (_, hero, _) = await gameOnTheMove(tester);
      await pause(tester);
      await resume(tester);

      // As a held key does, over and over.
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyD);
      final heroAt = hero.position.clone();
      await pumpFrames(tester, 10);

      expect(hero.position.x, greaterThan(heroAt.x));
    });

    testWidgets('a joystick let go of does not leave the hero walking '
        'after RESUME', (tester) async {
      final game = await pumpGamePage(tester);
      final hero = heroOf(game);
      // Bonfire draws the joystick 100 px in from the bottom left corner
      // and 80 px wide: on the 800x600 test screen its middle is (140, 460).
      final stick = await tester.startGesture(const Offset(140, 460));
      await stick.moveBy(const Offset(40, 0));
      final start = hero.position.x;
      await pumpFrames(tester, 5);
      expect(hero.position.x, greaterThan(start), reason: 'the stick is held');

      // By the back button: the hand is on the stick.
      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
      await stick.up();
      await resume(tester);

      final heroAt = hero.position.clone();
      await pumpFrames(tester, 30);
      expect(hero.position, heroAt);
    });
  });

  group('there is no pause menu', () {
    testWidgets('while the level is loading', (tester) async {
      comeBackWhenDone(tester);
      final game = await pumpGamePage(
        tester,
        whileLoading: () async {
          await tester.tap(find.byTooltip('Pause'));
          await tester.pump();
          expect(menu, findsNothing);

          await tester.binding.handlePopRoute();
          await tester.pump();
          expect(menu, findsNothing);
          expect(find.byType(GamePage), findsOneWidget, reason: 'back left');

          await leaveApp(tester);
          await comeBack(tester);
          expect(menu, findsNothing);
        },
      );

      expect(menu, findsNothing);
      expect(game.paused, isFalse);
    });

    testWidgets('while the hero is falling, or once YOU DIED is up', (
      tester,
    ) async {
      comeBackWhenDone(tester);
      final game = await pumpGamePage(tester);
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
      await runFrames(tester, 5);
      expect(find.text('YOU DIED'), findsNothing, reason: 'still falling');

      await tester.tap(find.byTooltip('Pause'));
      await tester.binding.handlePopRoute();
      await runFrames(tester, 5);
      expect(menu, findsNothing);
      expect(game.paused, isFalse, reason: 'the fall was stopped');

      await runFrames(tester, 120);
      expect(find.text('YOU DIED'), findsOneWidget);

      pauseButton(tester)();
      await tester.binding.handlePopRoute();
      await leaveApp(tester);
      await comeBack(tester);
      await runFrames(tester, 20);

      expect(menu, findsNothing);
      expect(find.text('YOU DIED'), findsOneWidget);
      expect(game.paused, isTrue);
    });

    testWidgets('once the run is won', (tester) async {
      comeBackWhenDone(tester);
      final game = await pumpGamePage(tester);
      game.query<LevelExit>().first.onExit();
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);

      pauseButton(tester)();
      await tester.binding.handlePopRoute();
      await leaveApp(tester);
      await comeBack(tester);
      await runFrames(tester, 20);

      expect(menu, findsNothing);
      expect(find.text('VICTORY'), findsOneWidget);
      expect(game.paused, isTrue);
    });

    testWidgets('twice: asked for by two presses, the back button and the '
        'app going to the background all at once, there is one', (
      tester,
    ) async {
      comeBackWhenDone(tester);
      final game = await pumpGamePage(tester);

      // Two presses before the app has drawn the first.
      await tester.tap(find.byTooltip('Pause'));
      await tester.tap(find.byTooltip('Pause'), warnIfMissed: false);
      pauseButton(tester)();
      await leaveApp(tester);
      await comeBack(tester);
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);

      // One RESUME is all it takes to be playing again.
      await resume(tester);
      expect(game.paused, isFalse);

      // Back and the button together.
      await tester.binding.handlePopRoute();
      pauseButton(tester)();
      await runFrames(tester, 20);
      expect(menu, findsOneWidget);
    });
  });

  group('when the app goes to the background', () {
    testWidgets('during play, the game pauses and the pause menu is there '
        'when the player comes back', (tester) async {
      comeBackWhenDone(tester);
      final (game, hero, enemy) = await gameOnTheMove(tester);

      await leaveApp(tester);
      expect(game.paused, isTrue);
      final heroAt = hero.position.clone();
      final enemyAt = enemy.position.clone();

      await comeBack(tester);
      await runFrames(tester, 60);

      expect(menu, findsOneWidget);
      expect(game.paused, isTrue, reason: 'it started again on its own');
      expect(hero.position, heroAt);
      expect(enemy.position, enemyAt);
      expect(hero.life.value, 100);

      await resume(tester);
      expect(game.paused, isFalse);
      await pumpFrames(tester, 10);
      expect(enemy.position, isNot(enemyAt));
    });

    testWidgets('with a dialog open, the dialog is all there is when the '
        'player comes back', (tester) async {
      comeBackWhenDone(tester);
      final game = await pumpGamePage(tester);
      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);

      await leaveApp(tester);
      await comeBack(tester);
      await runFrames(tester, 20);

      expect(menu, findsNothing);
      expect(find.text('CLOSE'), findsOneWidget);
      expect(game.paused, isTrue);

      await tester.tap(find.text('CLOSE'));
      await runFrames(tester, 20);
      expect(menu, findsNothing);
      expect(game.paused, isFalse);
    });

    testWidgets('from the menus, nothing is paused', (tester) async {
      comeBackWhenDone(tester);
      await pumpApp(tester, saveStore: MemorySaveStore());

      await leaveApp(tester);
      await comeBack(tester);
      await pumpFrames(tester, 5);

      expect(menu, findsNothing);
      expect(find.text('PLAY'), findsOneWidget);
    });
  });

  for (final screen in const [Size(360, 640), Size(640, 360)]) {
    final size = '${screen.width.toInt()}x${screen.height.toInt()}';

    testWidgets('on a $size screen the pause button overlaps nothing else, '
        'with the FPS counter, the boss bar and the touch controls on', (
      tester,
    ) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      settings.update(
        settings.value.copyWith(showFps: true, showVirtualJoystick: true),
      );
      final game = await pumpGamePage(tester);
      // In the forge room, close enough for the boss's bar to be up.
      final boss = bossOf(game);
      await placeHero(
        tester,
        game,
        Vector2(forgeWarden.spawnX - 70, forgeWarden.spawnY - 16),
      );
      for (var i = 0; i < 30 && !boss.brain.hasEngaged; i++) {
        await pumpFrames(tester);
      }
      await pumpFrames(tester, 3);
      expect(find.text('FORGE WARDEN'), findsOneWidget);

      Rect boxAround(Finder inside) {
        return tester.getRect(
          find.ancestor(of: inside, matching: find.byType(Container)).first,
        );
      }

      // All of it that takes a touch: the 48 px a button is given, which
      // is more than the 40 px disc drawn in the middle of it.
      final button = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.pause_rounded),
      );
      expect(
        button.contains(tester.getCenter(find.byTooltip('Pause'))),
        isTrue,
      );
      final others = {
        'the quit button': tester.getRect(find.byTooltip('Quit to main menu')),
        'the settings button': tester.getRect(find.byTooltip('Game Settings')),
        'the inventory button': tester.getRect(find.byTooltip('Inventory')),
        'the level name': tester.getRect(find.text('The Molten Depths')),
        'the health panel': boxAround(find.byIcon(Icons.favorite_rounded)),
        'the boss bar': boxAround(find.text('FORGE WARDEN')),
        'the FPS counter': tester.getRect(find.byType(FpsCounter)),
        'the attack button': tester.getRect(touchButton('Attack')),
        'the defend button': tester.getRect(touchButton('Defend')),
        'the hints pill': boxAround(
          find.byIcon(Icons.lightbulb_outline_rounded),
        ),
        // Bonfire's joystick: an 80 px circle 100 px in from the bottom
        // left corner, which takes touches up to 50 px outside itself.
        'the joystick': Rect.fromCircle(
          center: Offset(140, screen.height - 140),
          radius: 40,
        ).inflate(50),
      };

      final whole = Offset.zero & screen;
      // Big enough for a thumb.
      expect(button.width, greaterThanOrEqualTo(48));
      expect(button.height, greaterThanOrEqualTo(48));
      expect(whole.contains(button.topLeft), isTrue, reason: '$button');
      expect(whole.contains(button.bottomRight), isTrue, reason: '$button');
      for (final other in others.entries) {
        expect(
          whole.contains(other.value.topLeft) &&
              whole.contains(other.value.bottomRight) ||
              other.key == 'the joystick',
          isTrue,
          reason: '${other.key} at ${other.value} is off the screen',
        );
        expect(
          button.overlaps(other.value),
          isFalse,
          reason: 'the button at $button covers ${other.key} at ${other.value}',
        );
      }
      // The name of the level is still there to read, if not all of it.
      expect(others['the level name']!.width, greaterThanOrEqualTo(100));
      // Nothing ran off the edge of the row.
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a $size screen the whole pause menu is on the screen '
        'and every button of it can be pressed', (tester) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = await pumpGamePage(tester);
      await pause(tester);

      final whole = Offset.zero & screen;
      for (final label in const ['PAUSED', 'RESUME', 'SETTINGS', 'QUIT TO MENU']) {
        final box = tester.getRect(find.text(label));
        expect(whole.contains(box.topLeft), isTrue, reason: '$label at $box');
        expect(
          whole.contains(box.bottomRight),
          isTrue,
          reason: '$label at $box',
        );
      }
      for (final label in const ['RESUME', 'SETTINGS', 'QUIT TO MENU']) {
        expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
      }
      expect(tester.takeException(), isNull);

      // The one on top does on this screen what it does on any.
      await resume(tester);
      expect(game.paused, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
