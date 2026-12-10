import 'dart:async';

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;
const _moltenDepths = 1;

final _soldier = playableCharacters[1];
final _orc = playableCharacters[2];

/// A store holding [run] as the game saves it.
MemorySaveStore _storeWith(RunSave run) {
  return MemorySaveStore({GameSaves.runKey: run.encode()});
}

/// A store that finishes a write only when the test lets it, and records
/// the order writes were given to it in.
class _HeldStore extends MemorySaveStore {
  final List<Completer<void>> _held = [];
  final List<String> given = [];

  /// How many writes have been given and not let through.
  int get waiting => _held.where((write) => !write.isCompleted).length;

  /// Lets the oldest write that is waiting finish.
  void letOneThrough() {
    _held.firstWhere((write) => !write.isCompleted).complete();
  }

  Future<void> _hold(String what, void Function() apply) async {
    given.add(what);
    final gate = Completer<void>();
    _held.add(gate);
    await gate.future;
    apply();
  }

  @override
  Future<void> write(String key, String value) {
    return _hold(value, () => data[key] = value);
  }

  @override
  Future<void> delete(String key) {
    return _hold('delete', () => data.remove(key));
  }
}

/// A store in which everything fails.
class _BrokenStore implements SaveStore {
  int calls = 0;

  @override
  Future<String?> read(String key) {
    calls++;
    throw StateError('broken');
  }

  @override
  Future<void> write(String key, String value) {
    calls++;
    throw StateError('broken');
  }

  @override
  Future<void> delete(String key) {
    calls++;
    throw StateError('broken');
  }
}

void main() {
  tearDown(() {
    GameSettingsController.instance.resetToDefaults();
    gameSaves = GameSaves(MemorySaveStore());
  });

  Badge potionBadge(WidgetTester tester) =>
      tester.widget<Badge>(find.byType(Badge));

  /// The number on the inventory button: how many potions are carried.
  String? potionsShown(WidgetTester tester) {
    return (potionBadge(tester).label! as Text).data;
  }

  /// Kills [enemy] outright, as a blow from the hero would.
  void kill(SimpleEnemy enemy) {
    enemy.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
  }

  /// Stands the hero on the first thing lying in the level that is [item],
  /// and runs the game until it has been picked up.
  Future<void> pickUp(WidgetTester tester, BonfireGame game, GameItem item) async {
    final pickup = game.query<ItemPickup>().firstWhere((p) => p.item == item);
    await placeHero(tester, game, pickup.rectCollision.center.toVector2());
    for (var i = 0; i < 60 && pickup.isMounted; i++) {
      await pumpFrames(tester);
    }
    expect(pickup.isMounted, isFalse, reason: '${item.name} was not taken');
    await pumpFrames(tester, 2);
  }

  /// Kills the hero and runs the game until YOU DIED is up.
  Future<void> die(WidgetTester tester, BonfireGame game) async {
    heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await runFrames(tester, 12);
    for (var i = 0; i < 200 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await pumpFrames(tester);
    }
    expect(find.text('YOU DIED'), findsOneWidget);
  }

  /// Walks the hero out of the level, as far as the page can tell.
  void reachExit(BonfireGame game) => game.query<LevelExit>().first.onExit();

  /// Runs the menus for long enough for one page to have taken the place of
  /// another. Without waiting on real time, as [runFrames] does for the
  /// game's pictures: the menus need none, and with the start screen's
  /// blurred background on show each such wait takes a tenth of a second.
  Future<void> turnPage(WidgetTester tester) => pumpFrames(tester, 40);

  /// Runs the app until the start screen is the page on show and has read
  /// what is saved.
  Future<void> waitForStartScreen(WidgetTester tester) async {
    await turnPage(tester);
    expect(find.byType(GamePage), findsNothing);
    expect(find.text('PLAY'), findsOneWidget);
  }

  /// Taps CONTINUE on the start screen and runs the game it opens until
  /// level [levelIndex] has loaded.
  Future<BonfireGame> continueRun(WidgetTester tester, int levelIndex) async {
    await tester.tap(find.text('CONTINUE'));
    await turnPage(tester);
    return waitForLevel(tester, levelIndex);
  }

  group('starting a run', () {
    testWidgets('in the first dungeon saves it; a pickup and a kill there '
        'are saved as they happen; a death puts the save back to the '
        'dungeon\'s start, which is what TRY AGAIN plays', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(
        tester,
        levelIndex: _nightVault,
        character: _soldier,
        saveStore: store,
      );
      const asEntered = RunSave(heroId: 'soldier', dungeonIndex: _nightVault);
      expect(savedRunIn(store), asEntered);

      await pickUp(tester, game, healthPotion);
      expect(
        savedRunIn(store),
        const RunSave(heroId: 'soldier', dungeonIndex: _nightVault, potions: 1),
        reason: 'a pickup is saved at once',
      );
      kill(enemiesOf(game).first);
      await pumpFrames(tester, 2);
      expect(potionBadge(tester).isLabelVisible, isTrue);
      final progress = progressOf(tester).snapshot();
      expect(progress.xp, greaterThan(0));
      expect(
        savedRunIn(store),
        RunSave(
          heroId: 'soldier',
          dungeonIndex: _nightVault,
          potions: 1,
          level: progress.level,
          xp: progress.xp,
        ),
        reason: 'experience is saved at once',
      );

      await die(tester, game);
      expect(
        savedRunIn(store),
        asEntered,
        reason: 'what the hero gained in the dungeon is lost with it',
      );

      await tester.tap(find.text('TRY AGAIN'));
      await waitForNewGame(tester, after: game, levelIndex: _nightVault);

      // The save and the level TRY AGAIN starts are the same thing.
      expect(savedRunIn(store), asEntered);
      expect(potionBadge(tester).isLabelVisible, isFalse);
      expect(progressOf(tester).snapshot(), const ProgressSnapshot());
    });

    testWidgets('directly in The Molten Depths saves that dungeon', (
      tester,
    ) async {
      final store = MemorySaveStore();

      await pumpGamePage(tester, levelIndex: _moltenDepths, saveStore: store);

      expect(
        savedRunIn(store),
        const RunSave(heroId: 'dark_knight', dungeonIndex: _moltenDepths),
      );
    });

    testWidgets('with a level and belongings saves those too', (tester) async {
      final store = MemorySaveStore();

      await pumpGamePage(
        tester,
        saveStore: store,
        startingProgress: const ProgressSnapshot(level: 2, xp: 30),
        startingInventory: const InventorySnapshot(
          potions: 3,
          weapons: [emberBlade],
          equippedWeapon: null,
        ),
      );

      expect(
        savedRunIn(store),
        const RunSave(
          heroId: 'dark_knight',
          dungeonIndex: _moltenDepths,
          potions: 3,
          weaponIds: ['ember_blade'],
          level: 2,
          xp: 30,
        ),
      );
    });

    testWidgets('takes the place of a run that was saved', (tester) async {
      final store = _storeWith(
        const RunSave(heroId: 'orc', dungeonIndex: _moltenDepths, level: 4),
      );

      await pumpGamePage(
        tester,
        levelIndex: _moltenDepths,
        character: _soldier,
        saveStore: store,
      );

      expect(
        savedRunIn(store),
        const RunSave(heroId: 'soldier', dungeonIndex: _moltenDepths),
      );
    });
  });

  testWidgets('reaching the second dungeon saves the run again with what '
      'the hero carries and has become; what is picked up there is saved as '
      'it happens, until a death puts it back; a weapon equipped there and '
      'the potions carried survive leaving for the menu, and CONTINUE '
      'starts the dungeon again with them', (tester) async {
    final store = MemorySaveStore();
    final vault = await pumpGamePage(
      tester,
      levelIndex: _nightVault,
      saveStore: store,
    );

    // A potion, and a level or two from the vault's enemies.
    await pickUp(tester, vault, healthPotion);
    for (final enemy in enemiesOf(vault)) {
      kill(enemy);
    }
    await pumpFrames(tester, 2);
    final carried = progressOf(tester).snapshot();
    expect(carried.level, greaterThan(1));
    expect(savedRunIn(store)!.dungeonIndex, _nightVault);

    reachExit(vault);
    final depths = await waitForNewGame(
      tester,
      after: vault,
      levelIndex: _moltenDepths,
    );

    final asEntered = RunSave(
      heroId: 'dark_knight',
      dungeonIndex: _moltenDepths,
      potions: 1,
      level: carried.level,
      xp: carried.xp,
    );
    expect(savedRunIn(store), asEntered);

    // What is found in the depths is saved as it is found.
    await pickUp(tester, depths, emberBlade);
    await pickUp(tester, depths, healthPotion);
    expect(
      savedRunIn(store),
      RunSave(
        heroId: 'dark_knight',
        dungeonIndex: _moltenDepths,
        potions: 2,
        weaponIds: const ['ember_blade'],
        level: carried.level,
        xp: carried.xp,
      ),
    );

    // A death loses it, and TRY AGAIN plays what the save then holds.
    await die(tester, depths);
    expect(savedRunIn(store), asEntered);
    await tester.tap(find.text('TRY AGAIN'));
    final retry = await waitForNewGame(tester, after: depths);
    expect(savedRunIn(store), asEntered);
    expect(potionsShown(tester), '1');
    expect(progressOf(tester).snapshot(), carried);

    // The blade again, equipped this time from the inventory, and a potion;
    // then leave for the menu in the middle of the dungeon.
    await pickUp(tester, retry, emberBlade);
    await tester.tap(find.byTooltip('Inventory'));
    await runFrames(tester, 20);
    await tester.tap(find.text('EQUIP'));
    await runFrames(tester, 5);
    await tester.tap(find.text('CLOSE'));
    await runFrames(tester, 20);
    await pickUp(tester, retry, healthPotion);
    final asLeft = RunSave(
      heroId: 'dark_knight',
      dungeonIndex: _moltenDepths,
      potions: 2,
      weaponIds: const ['ember_blade'],
      equippedWeaponId: 'ember_blade',
      level: carried.level,
      xp: carried.xp,
    );
    expect(savedRunIn(store), asLeft);

    await tester.tap(find.byTooltip('Quit to main menu'));
    await runFrames(tester, 20);
    await tester.tap(find.text('LEAVE'));
    await waitForStartScreen(tester);

    expect(savedRunIn(store), asLeft);
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(
      find.text(
        'Dark Knight · The Molten Depths · LV ${carried.level}',
      ),
      findsOneWidget,
    );

    // And back in: the dungeon from its entrance, with what was carried.
    final continued = await continueRun(tester, _moltenDepths);
    final hero = heroOf(continued);

    expect(continued, isNot(same(retry)));
    expect(find.text('The Molten Depths'), findsOneWidget);
    expect(potionsShown(tester), '2');
    expect(progressOf(tester).snapshot(), carried);
    expect(hero.life.value, HeroProgress.maxLifeAt(carried.level));
    expect(hero.weaponDamageBonus, emberBlade.damageBonus);
    expect(
      hero.attackDamage,
      25 + emberBlade.damageBonus + HeroProgress.damageBonusAt(carried.level),
    );
    expect(savedRunIn(store), asLeft);
  });

  group('saving as it happens', () {
    testWidgets('a potion used and a weapon unequipped from the inventory '
        'are saved at once', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(
        tester,
        saveStore: store,
        startingInventory: const InventorySnapshot(
          potions: 2,
          weapons: [emberBlade],
          equippedWeapon: emberBlade,
        ),
      );
      heroOf(game).life.handleAttack(AttackOriginEnum.WORLD, 50, 'test');
      await pumpFrames(tester, 2);

      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);
      await tester.tap(find.text('USE'));
      await runFrames(tester, 5);
      expect(
        savedRunIn(store),
        const RunSave(
          heroId: 'dark_knight',
          dungeonIndex: _moltenDepths,
          potions: 1,
          weaponIds: ['ember_blade'],
          equippedWeaponId: 'ember_blade',
        ),
      );

      await tester.tap(find.text('UNEQUIP'));
      await runFrames(tester, 5);
      expect(
        savedRunIn(store),
        const RunSave(
          heroId: 'dark_knight',
          dungeonIndex: _moltenDepths,
          potions: 1,
          weaponIds: ['ember_blade'],
        ),
      );
    });

    testWidgets('nothing is saved once the run is won, not even a pickup '
        'that comes after VICTORY', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(tester, saveStore: store);

      reachExit(game);
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);
      expect(store.data.containsKey(GameSaves.runKey), isFalse);

      game.query<ItemPickup>().first.onPickup(healthPotion);
      await runFrames(tester, 5);
      expect(store.data.containsKey(GameSaves.runKey), isFalse);
    });
  });

  group('a run that ends', () {
    testWidgets('in victory is no longer saved, and the start screen does '
        'not offer to continue it', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(tester, saveStore: store);
      expect(savedRunIn(store), isNotNull);

      reachExit(game);
      await runFrames(tester, 20);

      expect(find.text('VICTORY'), findsOneWidget);
      expect(store.data.containsKey(GameSaves.runKey), isFalse);

      await tester.tap(find.text('MAIN MENU'));
      await waitForStartScreen(tester);

      expect(find.text('CONTINUE'), findsNothing);
      expect(store.data.containsKey(GameSaves.runKey), isFalse);
    });

    testWidgets('in death is still saved, and the start screen offers to '
        'continue it', (tester) async {
      final store = MemorySaveStore();
      final game = await pumpGamePage(
        tester,
        character: _soldier,
        saveStore: store,
        startingProgress: const ProgressSnapshot(level: 2),
      );
      const asEntered = RunSave(
        heroId: 'soldier',
        dungeonIndex: _moltenDepths,
        level: 2,
      );

      await die(tester, game);
      await tester.tap(find.text('MAIN MENU'));
      await waitForStartScreen(tester);

      expect(savedRunIn(store), asEntered);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(
        find.text('Soldier · The Molten Depths · LV 2'),
        findsOneWidget,
      );
    });
  });

  group('CONTINUE', () {
    testWidgets('opens the saved dungeon with the saved hero, potions, '
        'equipped weapon, damage, level, experience and life', (tester) async {
      const saved = RunSave(
        heroId: 'orc',
        dungeonIndex: _moltenDepths,
        potions: 2,
        weaponIds: ['ember_blade'],
        equippedWeaponId: 'ember_blade',
        level: 3,
        xp: 40,
      );
      final store = _storeWith(saved);
      await pumpApp(tester, saveStore: store);

      final game = await continueRun(tester, _moltenDepths);
      final hero = heroOf(game);

      // The dungeon: the depths and its boss, not the vault.
      expect(find.text('The Molten Depths'), findsOneWidget);
      expect(game.query<DungeonBoss>(), hasLength(1));
      // The hero.
      expect(hero.character, same(_orc));
      expect(find.text('ORC'), findsOneWidget);
      // Potions.
      expect(potionBadge(tester).isLabelVisible, isTrue);
      expect(potionsShown(tester), '2');
      // Level and experience, and the life a hero of that level has, full.
      expect(progressOf(tester).snapshot(), const ProgressSnapshot(level: 3, xp: 40));
      expect(hero.life.max, 120);
      expect(hero.life.value, 120);
      expect(find.text('120/120'), findsOneWidget);
      // The damage: an orc's 25, the blade's 10, and 4 for level 3.
      expect(hero.weaponDamageBonus, emberBlade.damageBonus);
      expect(hero.attackDamage, 39);

      // The blade is in the weapon slot, not only in the bag.
      await tester.tap(find.byTooltip('Inventory'));
      await runFrames(tester, 20);
      expect(find.text('UNEQUIP'), findsOneWidget);
      expect(find.text('Attack damage: 39'), findsOneWidget);
      expect(find.text('${healthPotion.name} ×2'), findsOneWidget);
      await tester.tap(find.text('CLOSE'));
      await runFrames(tester, 20);

      // Continuing is not progress: the save is what it was.
      expect(savedRunIn(store), saved);

      // Back out of the game, and the run is still there to continue. The
      // back button pauses now, and the way out is through the pause menu.
      await tester.binding.handlePopRoute();
      await runFrames(tester, 20);
      await tester.tap(find.text('QUIT TO MENU'));
      await runFrames(tester, 20);
      await tester.tap(find.text('LEAVE'));
      await waitForStartScreen(tester);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(savedRunIn(store), saved);
    });

    testWidgets('opens the first dungeon for a run saved there', (tester) async {
      final store = _storeWith(
        const RunSave(
          heroId: 'soldier',
          dungeonIndex: _nightVault,
          potions: 1,
          level: 2,
          xp: 10,
        ),
      );
      await pumpApp(tester, saveStore: store);

      final game = await continueRun(tester, _nightVault);
      final hero = heroOf(game);

      expect(find.text('The Night Vault'), findsOneWidget);
      expect(game.query<DungeonBoss>(), isEmpty);
      expect(hero.character, same(_soldier));
      expect(potionsShown(tester), '1');
      expect(progressOf(tester).snapshot(), const ProgressSnapshot(level: 2, xp: 10));
      expect(hero.life.max, 110);
      // A soldier's 20, and 2 for level 2. No weapon.
      expect(hero.attackDamage, 22);
    });

    testWidgets('plays a save that had to be put right', (tester) async {
      final store = MemorySaveStore({
        GameSaves.runKey:
            '{"version": 1, "hero": "dark_knight", "dungeon": 1, '
            '"potions": 500, "weapons": ["bow", "ember_blade"], '
            '"equipped": "bow", "level": 99, "xp": -7}',
      });
      await pumpApp(tester, saveStore: store);

      final game = await continueRun(tester, _moltenDepths);
      final hero = heroOf(game);

      expect(progressOf(tester).snapshot(), const ProgressSnapshot(level: 8));
      expect(hero.life.max, HeroProgress.maxLifeAt(8));
      expect(potionsShown(tester), '99');
      // The blade is carried and nothing is equipped.
      expect(hero.weaponDamageBonus, 0);
      // What is saved now is the run as it was put right.
      expect(
        savedRunIn(store),
        const RunSave(
          heroId: 'dark_knight',
          dungeonIndex: _moltenDepths,
          potions: 99,
          weaponIds: ['ember_blade'],
          level: 8,
        ),
      );
    });
  });

  group('PLAY with a run saved', () {
    const saved = RunSave(heroId: 'orc', dungeonIndex: _moltenDepths, level: 4);

    testWidgets('replaces it only when the new run\'s dungeon begins, and '
        'asks first', (tester) async {
      final store = _storeWith(saved);
      await pumpApp(tester, saveStore: store);

      await tester.tap(find.text('PLAY'));
      await turnPage(tester);
      expect(savedRunIn(store), saved, reason: 'PLAY only looks');

      await tester.tap(find.text('The Molten Depths'));
      await turnPage(tester);
      expect(savedRunIn(store), saved, reason: 'so does choosing a dungeon');

      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await turnPage(tester);
      expect(find.text('Start a new run?'), findsOneWidget);
      expect(
        find.textContaining('Orc · The Molten Depths · LV 4'),
        findsOneWidget,
      );
      expect(savedRunIn(store), saved, reason: 'and so does being asked');

      await tester.tap(find.text('START NEW RUN'));
      await turnPage(tester);
      await waitForLevel(tester, _moltenDepths);

      expect(
        savedRunIn(store),
        const RunSave(heroId: 'dark_knight', dungeonIndex: _moltenDepths),
      );
      expect(progressOf(tester).snapshot(), const ProgressSnapshot());
    });

    testWidgets('keeps it if the player backs out, and the start screen '
        'still offers it', (tester) async {
      final store = _storeWith(saved);
      await pumpApp(tester, saveStore: store);
      await tester.tap(find.text('PLAY'));
      await turnPage(tester);
      await tester.tap(find.text('The Molten Depths'));
      await turnPage(tester);
      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await turnPage(tester);

      await tester.tap(find.text('CANCEL'));
      await turnPage(tester);
      // Back to the dungeons, and back to the start.
      await tester.binding.handlePopRoute();
      await turnPage(tester);
      await tester.binding.handlePopRoute();
      await turnPage(tester);

      expect(savedRunIn(store), saved);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(
        find.text('Orc · The Molten Depths · LV 4'),
        findsOneWidget,
      );
    });
  });

  testWidgets('PLAY with nothing saved goes straight into the dungeon and '
      'saves the new run; backing out to the start screen then finds '
      'CONTINUE', (tester) async {
    final store = MemorySaveStore();
    await pumpApp(tester, saveStore: store);
    expect(find.text('CONTINUE'), findsNothing);

    await tester.tap(find.text('PLAY'));
    await turnPage(tester);
    await tester.tap(find.text('The Molten Depths'));
    await turnPage(tester);
    expect(store.data, isEmpty, reason: 'nothing has begun');
    await tester.tap(find.textContaining('ENTER THE DUNGEON'));
    await turnPage(tester);
    await waitForLevel(tester, _moltenDepths);

    expect(find.text('Start a new run?'), findsNothing);
    expect(
      savedRunIn(store),
      const RunSave(heroId: 'dark_knight', dungeonIndex: _moltenDepths),
    );

    // The start screen under all this was built before there was a save.
    // The back button no longer goes down to it: it pauses, and leaving
    // through the pause menu shows a start screen that reads the save.
    await tester.binding.handlePopRoute();
    await runFrames(tester, 20);
    await tester.tap(find.text('QUIT TO MENU'));
    await runFrames(tester, 20);
    await tester.tap(find.text('LEAVE'));
    await waitForStartScreen(tester);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(
      find.text('Dark Knight · The Molten Depths · LV 1'),
      findsOneWidget,
    );
  });

  group('a store that misbehaves', () {
    testWidgets('by failing at everything leaves the game playable to the '
        'end', (tester) async {
      final store = _BrokenStore();
      final vault = await pumpGamePage(
        tester,
        levelIndex: _nightVault,
        saveStore: store,
      );
      await pickUp(tester, vault, healthPotion);

      reachExit(vault);
      final depths = await waitForNewGame(
        tester,
        after: vault,
        levelIndex: _moltenDepths,
      );
      expect(potionBadge(tester).isLabelVisible, isTrue);

      await die(tester, depths);
      await tester.tap(find.text('TRY AGAIN'));
      final retry = await waitForNewGame(tester, after: depths);

      reachExit(retry);
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);
      await tester.tap(find.text('MAIN MENU'));
      await waitForStartScreen(tester);

      expect(tester.takeException(), isNull);
      expect(store.calls, greaterThan(2), reason: 'saving was tried');
      expect(find.text('CONTINUE'), findsNothing);
    });

    testWidgets('by being slow cannot leave the save of an earlier dungeon '
        'on top of a later one', (tester) async {
      final store = _HeldStore();
      final vault = await pumpGamePage(
        tester,
        levelIndex: _nightVault,
        // However long the levels take to load, no write is given up on.
        saves: GameSaves(store, writeTimeout: const Duration(hours: 1)),
      );
      // The save made on entering the vault has not finished.
      expect(store.given, hasLength(1));
      expect(store.waiting, 1);

      reachExit(vault);
      await waitForNewGame(tester, after: vault, levelIndex: _moltenDepths);

      // The save for the depths waits its turn: given both at once, a
      // store may finish them in either order.
      expect(store.given, hasLength(1));

      store.letOneThrough();
      await runFrames(tester, 2);
      expect(store.given, hasLength(2));
      expect(savedRunIn(store)!.dungeonIndex, _nightVault);
      store.letOneThrough();
      await runFrames(tester, 2);

      expect(savedRunIn(store)!.dungeonIndex, _moltenDepths);
      expect(store.waiting, 0);
    });

    testWidgets('by finishing a write after the page has gone disturbs '
        'nothing', (tester) async {
      final store = _HeldStore();
      await pumpGamePage(tester, saveStore: store);
      expect(store.waiting, 1);

      // Leave the game page, as quitting to the menu does.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
      store.letOneThrough();
      await runFrames(tester, 5);

      expect(tester.takeException(), isNull);
      expect(savedRunIn(store), isNotNull);
    });

    testWidgets('by never finishing a write does not stop the game or the '
        'next save', (tester) async {
      final store = _HeldStore();
      final game = await pumpGamePage(tester, saveStore: store);
      expect(game.paused, isFalse);

      reachExit(game);
      await runFrames(tester, 20);
      expect(find.text('VICTORY'), findsOneWidget);

      // Past the time a write is given: the delete gets its turn.
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(store.given, hasLength(2));
      expect(store.given.last, 'delete');
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
