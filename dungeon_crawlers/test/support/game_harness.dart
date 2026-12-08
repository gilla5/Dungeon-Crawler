import 'package:bonfire/base/listener_game_widget.dart';
import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/util/map_assets_manager.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/objects/level_exit.dart';
import 'package:dungeon_crawlers/player/hero_player.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

/// Shows a [GamePage] and runs it until the map, the player and the page's
/// own reference to the game are all in place.
///
/// [whileLoading] runs after the page's first frame, before the level has
/// loaded.
Future<BonfireGame> pumpGamePage(
  WidgetTester tester, {
  int levelIndex = lastLevelIndex,
  PlayableCharacter character = defaultPlayableCharacter,
  Future<void> Function()? whileLoading,
}) async {
  // Image and sprite caches are static. A load left unfinished by an earlier
  // test in the same file would never complete in this one.
  Flame.images.clearCache();
  MapAssetsManager.spriteCache.clear();
  MapAssetsManager.spriteAnimationCache.clear();
  rootBundle.clear();

  await tester.pumpWidget(
    MaterialApp(
      home: GamePage(character: character, levelIndex: levelIndex),
    ),
  );
  await whileLoading?.call();

  bool mapLoaded() {
    final game = currentGame(tester);
    return game.isLoaded &&
        (game.player?.isMounted ?? false) &&
        game.query<LevelExit>().isNotEmpty;
  }

  for (var i = 0; i < 600 && !mapLoaded(); i++) {
    await runFrames(tester, 1);
  }
  expect(mapLoaded(), isTrue, reason: 'the game did not finish loading');

  // A few more frames so Bonfire reports the game as ready to the page.
  await runFrames(tester, 10);
  return currentGame(tester);
}
