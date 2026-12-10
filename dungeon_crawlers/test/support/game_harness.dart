import 'dart:math';

import 'package:bonfire/base/listener_game_widget.dart';
import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';
import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/enemies/boss_type.dart';
import 'package:dungeon_crawlers/enemies/dungeon_boss.dart';
import 'package:dungeon_crawlers/enemies/dungeon_enemy.dart';
import 'package:dungeon_crawlers/enemies/enemy_spawns.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:dungeon_crawlers/hud/xp_bar.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/run_checkpoint.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_audio.dart';

export 'recording_audio.dart';

/// The Molten Depths: the last level and the smaller map, so it loads faster.
const lastLevelIndex = 1;

/// The Bonfire game currently shown by the [GamePage] under test.
BonfireGame currentGame(WidgetTester tester) {
  final widget = tester.widget<ListenerGameWidget<BonfireGame>>(
    find.byWidgetPredicate((w) => w is ListenerGameWidget<BonfireGame>),
  );
  return widget.game!;
}

HeroPlayer heroOf(BonfireGame game) => game.player! as HeroPlayer;

/// The level and experience of the run the [GamePage] under test is
/// playing: what its HUD is showing, not a copy.
HeroProgress progressOf(WidgetTester tester) {
  return tester.widget<XpBar>(find.byType(XpBar)).progress;
}

/// How full the HUD draws the experience bar, from 0 to 1.
double xpBarFill(WidgetTester tester) {
  final bar = tester.widget<LinearProgressIndicator>(
    find.descendant(
      of: find.byType(XpBar),
      matching: find.byType(LinearProgressIndicator),
    ),
  );
  return bar.value!;
}

/// The enemies each level starts with, by level index.
const levelEnemySpawns = [nightVaultEnemySpawns, moltenDepthsEnemySpawns];

/// The boss each level has, by level index; null where there is none.
const levelBosses = <BossType?>[vaultKeeper, forgeWarden];

/// The boss of the level [game] is playing. Only for a level that has one.
DungeonBoss bossOf(BonfireGame game) => game.query<DungeonBoss>().single;

/// Moves the hero so that the middle of its body is on [point], brings the
/// camera with it at once, and runs a few frames so that the walls around
/// the new place are there. The camera would otherwise take its time to
/// follow, and the map only has walls near what the camera shows.
Future<void> placeHero(
  WidgetTester tester,
  BonfireGame game,
  Vector2 point,
) async {
  final hero = heroOf(game);
  hero.position += point - hero.rectCollision.center.toVector2();
  // Where the camera comes to rest when it follows the hero: on the middle
  // of the sprite. (Near the edge of the map it stops short of that.)
  game.camera.position = hero.position + hero.size / 2;
  await pumpFrames(tester, 5);
}

/// The enemies in [game] that have not been defeated.
List<DungeonEnemy> enemiesOf(BonfireGame game) {
  return game.query<DungeonEnemy>().where((e) => !e.isDead).toList();
}

/// How far apart the middles of the hero's and [enemy]'s bodies are.
double distanceToHero(BonfireGame game, DungeonEnemy enemy) {
  return (heroOf(game).rectCollision.center - enemy.rectCollision.center)
      .distance;
}

/// Puts a new enemy into the running game with the middle of its body
/// [offset] from the middle of the hero's, and runs the game until it is in
/// the world. A level's own enemies are too far from the hero to test with.
Future<DungeonEnemy> addEnemy(
  WidgetTester tester,
  BonfireGame game, {
  required Vector2 offset,
  EnemyType type = vaultSentry,
  void Function(EnemyType type)? onDefeated,
  void Function(GameItem item)? onPickup,
  Random? random,
}) async {
  final enemy = DungeonEnemy(
    type: type,
    bodyCentre: heroOf(game).rectCollision.center.toVector2() + offset,
    onDefeated: onDefeated,
    onPickup: onPickup,
    random: random,
  );
  game.add(enemy);
  for (var i = 0; i < 200 && !enemy.isMounted; i++) {
    await runFrames(tester, 1);
  }
  expect(enemy.isMounted, isTrue, reason: 'the enemy did not load');
  return enemy;
}

/// Whether [game] has loaded all of level [levelIndex]: the map, the hero,
/// every enemy the level starts with, and its boss if it has one.
bool levelLoaded(BonfireGame game, int levelIndex) {
  return game.isLoaded &&
      (game.player?.isMounted ?? false) &&
      game.query<LevelExit>().isNotEmpty &&
      game.query<DungeonEnemy>().length >=
          levelEnemySpawns[levelIndex].length &&
      (levelBosses[levelIndex] == null || game.query<DungeonBoss>().isNotEmpty);
}

/// Runs frames until the page shows a different, loaded game than [after],
/// as it does after TRY AGAIN or a level exit.
Future<BonfireGame> waitForNewGame(
  WidgetTester tester, {
  required BonfireGame after,
  int levelIndex = lastLevelIndex,
}) async {
  bool ready() {
    final game = currentGame(tester);
    return !identical(game, after) && levelLoaded(game, levelIndex);
  }

  for (var i = 0; i < 600 && !ready(); i++) {
    await runFrames(tester, 1);
  }
  expect(ready(), isTrue, reason: 'the new level did not finish loading');
  await runFrames(tester, 10);
  return currentGame(tester);
}

/// The on-screen action button a screen reader calls [label]: 'Attack' or
/// 'Defend'. The buttons show an icon and no text, so that is their only name.
Finder touchButton(String label) {
  return find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == label,
  );
}

/// Runs the game for [frames] frames. Image decoding needs real time, which
/// the test clock does not provide, so each frame also waits a moment for real.
Future<void> runFrames(WidgetTester tester, [int frames = 5]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Advances a loaded level by [frames] frames without waiting on real time.
/// Enough for movement and collisions; use [runFrames] when something new has
/// to be decoded, such as an attack animation.
Future<void> pumpFrames(WidgetTester tester, [int frames = 1]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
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
    seen = seen || game.world.children.whereType<DamageHitbox>().isNotEmpty;
  }
  return seen;
}

/// What a hit of 20 costs the hero: 20, or 10 behind a guard.
double costOfHit(HeroPlayer hero) {
  final before = hero.life.value;
  hero.life.handleAttack(AttackOriginEnum.WORLD, 20, 'test');
  return before - hero.life.value;
}

/// How many dungeons the game has, which a save has to be read against.
const dungeonCount = 2;

/// Makes [store] the place the game saves to and loads from, as `main`
/// does with the device's storage, and forgets what was known of any other.
void useSaveStore(SaveStore store) {
  gameSaves = GameSaves(store);
}

/// The run saved in [store], or null if it holds none that can be played.
RunSave? savedRunIn(MemorySaveStore store) {
  return RunSave.decode(
    store.data[GameSaves.runKey],
    saveCatalog(dungeonCount: dungeonCount),
  );
}

/// Gives the game a new [RecordingAudio] to play through, as `main` gives
/// it the device's, and returns it. [pumpGamePage] and [pumpApp] do this
/// for every test, so that no test hears what the one before it played;
/// [audioOf] finds it again.
///
/// The settings in force are the volumes it starts with, and the gaps
/// between sounds are counted on the test's clock: the time that
/// `tester.pump` moves, which is the time the game under test runs on.
RecordingAudio useRecordingAudio(WidgetTester tester) {
  final audio = RecordingAudio();
  gameSounds = GameSounds(
    audio,
    settings: GameSettingsController.instance.value,
    clock: () =>
        tester.binding.clock.now().microsecondsSinceEpoch /
        Duration.microsecondsPerSecond,
  );
  return audio;
}

/// What the game has asked to be played since the test's page was shown.
RecordingAudio audioOf(WidgetTester tester) {
  return gameSounds.device as RecordingAudio;
}

/// Empties the image and sprite caches. They are static, and a load left
/// unfinished by an earlier test in the same file would never complete in
/// the next one.
void clearGameCaches() {
  Flame.images.clearCache();
  MapAssetsManager.spriteCache.clear();
  MapAssetsManager.spriteAnimationCache.clear();
  rootBundle.clear();
}

/// Runs frames until the page on screen has loaded all of level
/// [levelIndex] and has been told so by Bonfire.
Future<BonfireGame> waitForLevel(WidgetTester tester, int levelIndex) async {
  bool mapLoaded() {
    final shown = find.byWidgetPredicate(
      (w) => w is ListenerGameWidget<BonfireGame>,
    );
    return shown.evaluate().isNotEmpty &&
        levelLoaded(currentGame(tester), levelIndex);
  }

  for (var i = 0; i < 600 && !mapLoaded(); i++) {
    await runFrames(tester, 1);
  }
  expect(mapLoaded(), isTrue, reason: 'the game did not finish loading');

  // A few more frames so Bonfire reports the game as ready to the page.
  await runFrames(tester, 10);
  return currentGame(tester);
}

/// Starts the whole app, as `main` does but saving to [saveStore], and
/// runs it until the start screen has read what is saved there. No game is
/// running yet: use [waitForLevel] once a test has started one.
Future<void> pumpApp(
  WidgetTester tester, {
  required SaveStore saveStore,
}) async {
  clearGameCaches();
  useSaveStore(saveStore);
  useRecordingAudio(tester);
  await tester.pumpWidget(const MyApp());
  // No real time is waited for here, as [runFrames] would: nothing on the
  // menus needs it, and with the start screen's blurred background on show
  // each such wait takes a tenth of a second.
  await pumpFrames(tester, 3);
}

/// Shows a [GamePage] and runs it until the map, the player, the level's
/// enemies and the page's own reference to the game are all in place.
///
/// [whileLoading] runs after the page's first frame, before the level has
/// loaded. [startingProgress] and [startingInventory] are the level, the
/// experience and the belongings the run starts with: those of a new run,
/// unless given. The page saves to [saveStore], which is a new, empty one
/// unless given, so that no test finds a run saved by the test before it;
/// or through [saves], for a test that needs to say how long a write may
/// take. What the page plays goes to a new [RecordingAudio]: see [audioOf].
Future<BonfireGame> pumpGamePage(
  WidgetTester tester, {
  int levelIndex = lastLevelIndex,
  PlayableCharacter character = defaultPlayableCharacter,
  Future<void> Function()? whileLoading,
  ProgressSnapshot startingProgress = const ProgressSnapshot(),
  InventorySnapshot startingInventory = const InventorySnapshot.empty(),
  SaveStore? saveStore,
  GameSaves? saves,
}) async {
  clearGameCaches();
  gameSaves = saves ?? GameSaves(saveStore ?? MemorySaveStore());
  useRecordingAudio(tester);

  await tester.pumpWidget(
    MaterialApp(
      home: GamePage(
        character: character,
        levelIndex: levelIndex,
        startingProgress: startingProgress,
        startingInventory: startingInventory,
      ),
    ),
  );
  await whileLoading?.call();

  return waitForLevel(tester, levelIndex);
}
