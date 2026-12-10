// The whole play loop, from the start screen and back to it, both ways it
// can end. Other tests cover each step alone, starting from a game page
// mounted directly; these go through the menus as a player does.

import 'package:bonfire/bonfire.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

const _nightVault = 0;
const _moltenDepths = 1;

void main() {
  tearDown(() {
    GameSettingsController.instance.resetToDefaults();
    gameSaves = GameSaves(MemorySaveStore());
  });

  /// Runs the menus long enough for one page to take another's place.
  Future<void> turnPage(WidgetTester tester) => pumpFrames(tester, 40);

  /// From the start screen: PLAY, the dungeon called [dungeon], the first
  /// hero, ENTER THE DUNGEON; and runs the game until level [levelIndex]
  /// has loaded.
  Future<BonfireGame> newGame(
    WidgetTester tester,
    String dungeon,
    int levelIndex,
  ) async {
    await tester.tap(find.text('PLAY'));
    await turnPage(tester);
    await tester.tap(find.text(dungeon));
    await turnPage(tester);
    await tester.tap(find.textContaining('ENTER THE DUNGEON'));
    await turnPage(tester);
    return waitForLevel(tester, levelIndex);
  }

  /// Runs the game until YOU DIED is up.
  Future<void> waitForYouDied(WidgetTester tester) async {
    for (var i = 0; i < 300 && find.text('YOU DIED').evaluate().isEmpty; i++) {
      await runFrames(tester, 1);
    }
    expect(find.text('YOU DIED'), findsOneWidget);
  }

  /// Runs the app until the start screen is the page on show.
  Future<void> waitForStartScreen(WidgetTester tester) async {
    await turnPage(tester);
    expect(find.byType(GamePage), findsNothing);
    expect(find.text('PLAY'), findsOneWidget);
  }

  testWidgets('lose: an enemy\'s strike kills the hero, YOU DIED offers '
      'TRY AGAIN, which restarts the dungeon, and MAIN MENU, which goes '
      'back to the start screen', (tester) async {
    await pumpApp(tester, saveStore: MemorySaveStore());
    final game = await newGame(tester, 'The Molten Depths', _moltenDepths);
    final hero = heroOf(game);
    expect(find.text('100/100'), findsOneWidget);

    // Leave the hero with less life than one of the sentry's strikes, so
    // that it is the enemy's blow, and nothing else, that kills.
    hero.life.handleAttack(
      AttackOriginEnum.WORLD,
      100 - vaultSentry.damage / 2,
      'test',
    );
    await runFrames(tester, 5);
    expect(hero.isDead, isFalse);
    expect(find.text('YOU DIED'), findsNothing);

    await addEnemy(tester, game, offset: Vector2(30, 0));
    for (var i = 0; i < 300 && !hero.isDead; i++) {
      await pumpFrames(tester);
    }
    expect(hero.isDead, isTrue, reason: 'the sentry\'s strike did not kill');

    await waitForYouDied(tester);
    expect(game.paused, isTrue, reason: 'nothing moves behind YOU DIED');
    expect(find.text('TRY AGAIN'), findsOneWidget);
    expect(find.text('MAIN MENU'), findsOneWidget);

    // TRY AGAIN: the same dungeon, a new game, a whole hero.
    await tester.tap(find.text('TRY AGAIN'));
    final retry = await waitForNewGame(tester, after: game);
    expect(find.text('YOU DIED'), findsNothing);
    expect(find.text('The Molten Depths'), findsOneWidget);
    expect(find.text('100/100'), findsOneWidget);
    expect(retry.paused, isFalse);

    // Die again, and this time take MAIN MENU.
    heroOf(retry).life.handleAttack(AttackOriginEnum.WORLD, 1000, 'test');
    await waitForYouDied(tester);
    await tester.tap(find.text('MAIN MENU'));
    await waitForStartScreen(tester);
    expect(find.text('YOU DIED'), findsNothing);
  });

  testWidgets('win: the Vault Keeper holds The Night Vault\'s exit shut until '
      'it dies, through it into The Molten Depths, the Forge Warden holds '
      'that exit shut until it dies, stepping on the open exit shows '
      'VICTORY, and MAIN MENU goes back to the start screen with nothing to '
      'continue', (tester) async {
    await pumpApp(tester, saveStore: MemorySaveStore());
    final vault = await newGame(tester, 'The Night Vault', _nightVault);
    expect(find.text('The Night Vault'), findsOneWidget);

    // The vault's exit is shut until its boss is dead. The whole fight is
    // not what is tested.
    final vaultExit = vault.query<LevelExit>().first;
    expect(vaultExit.locked, isTrue);
    final keeper = vault.query<DungeonBoss>().single;
    expect(keeper.type, vaultKeeper);
    keeper.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
    await pumpFrames(tester, 2);
    expect(keeper.isDead, isTrue);
    expect(vaultExit.locked, isFalse);

    // Walk onto the vault's exit.
    await placeHero(tester, vault, vaultExit.rectCollision.center.toVector2());
    final depths = await waitForNewGame(
      tester,
      after: vault,
      levelIndex: _moltenDepths,
    );
    expect(find.text('The Molten Depths'), findsOneWidget);
    expect(find.text('VICTORY'), findsNothing);

    final exits = depths.query<LevelExit>().toList();
    expect(exits.every((exit) => exit.locked), isTrue);

    // Into the forge room, beside the boss, until it notices.
    final boss = depths.query<DungeonBoss>().single;
    await placeHero(
      tester,
      depths,
      Vector2(forgeWarden.spawnX, forgeWarden.spawnY) - Vector2(60, 16),
    );
    for (var i = 0; i < 30 && !boss.brain.hasEngaged; i++) {
      await pumpFrames(tester);
    }
    expect(boss.brain.hasEngaged, isTrue);

    // The hero's own blows land on it.
    final before = boss.life.value;
    heroOf(depths).execAttack();
    for (var i = 0; i < 60 && boss.life.value == before; i++) {
      await runFrames(tester, 1);
    }
    expect(boss.life.value, lessThan(before), reason: 'the blow missed');
    expect(exits.every((exit) => exit.locked), isTrue);

    // The rest of its life at once: a whole fight is not what is tested.
    boss.life.handleAttack(AttackOriginEnum.PLAYER_OR_ALLY, 1000, 'test');
    await pumpFrames(tester, 2);
    expect(boss.isDead, isTrue);
    expect(exits.any((exit) => exit.locked), isFalse);
    expect(find.text('VICTORY'), findsNothing, reason: 'not until the exit');

    // Walk onto the open exit.
    await placeHero(
      tester,
      depths,
      exits.first.rectCollision.center.toVector2(),
    );
    await runFrames(tester, 30);
    expect(find.text('VICTORY'), findsOneWidget);
    expect(depths.paused, isTrue);

    await tester.tap(find.text('MAIN MENU'));
    await waitForStartScreen(tester);
    expect(find.text('VICTORY'), findsNothing);
    expect(find.text('CONTINUE'), findsNothing, reason: 'the run is over');
  });
}
