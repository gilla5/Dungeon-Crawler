# Testing

The suite has 887 tests in `dungeon_crawlers/test/`. All of them pass at
commit `7dc9017`. A full run takes about 2.5 to 3 minutes.

```bash
cd dungeon_crawlers
flutter test --no-pub                          # everything
flutter test --no-pub test/boss_brain_test.dart  # one file
flutter test --no-pub --name "Vault Keeper"    # tests whose name matches
```

## What is tested where

| Kind | Files | Speed |
| --- | --- | --- |
| **Rules.** Plain Dart, no engine. | `enemy_brain`, `boss_brain`, `detour`, `hero_combat`, `hero_progress`, `inventory`, `run_save`, `settings_save`, `game_saves`, `save_store`, `run_checkpoint`, `sound_mix`, `sound_rate_limit`, `hud_messages`, `visual_presets` | Fast |
| **Balance.** Plays fights and runs out on paper. | `boss_brain_test` (boss fights frame by frame), `progression_balance_test` (XP and levels across a whole run) | Fast |
| **Data against maps.** | `night_vault_map`, `molten_depths_map`, `enemy_spawns`, `boss_type`, `tile_seams`, `wall_torch` | Medium |
| **Components** in a running Bonfire game | `hero_player_*`, `hero_wall_slide`, `traps`, `spike_trap`, `potion_drop` | Slow |
| **The game page**, a whole level | `game_page_*` | Slow |
| **The app**, from `main` | `main_startup`, `start_screen`, `play_loop`, `map_selection`, `character_gallery`, `widget_test` | Slow |
| **Widgets** | `settings_dialog`, `controls_hint`, `touch_action_buttons`, `xp_bar`, `life_text`, `attack_label`, `dialog_shape`, `fps_counter`, `inventory_panel_progress` | Fast |
| **Assets and sound** | `audio_assets`, `game_sounds`, `game_page_audio`, `settings_audio` | Fast to medium |

`play_loop_test.dart` is the end-to-end test. It plays a run from the start
screen to VICTORY, killing both bosses on the way.

## The harness

`test/support/` holds the shared helpers. Use them instead of writing new
copies.

| Helper | What it does |
| --- | --- |
| `pumpGamePage(tester, ...)` | Shows a `GamePage` and waits until the map, hero, enemies and boss are loaded. It gives the page a fresh in-memory save store and a `RecordingAudio`. |
| `pumpApp(tester, ...)` | Starts the whole app the way `main` does, but saving to a store you pass in |
| `waitForLevel`, `waitForNewGame` | Wait for a level to load, or for a new attempt after TRY AGAIN or an exit |
| `runFrames` / `pumpFrames` | Run frames with or without real-time waits. Use `runFrames` when an image has to be decoded, such as the first swing. |
| `currentGame`, `heroOf`, `bossOf`, `enemiesOf`, `progressOf` | Find things in the running game |
| `placeHero`, `addEnemy`, `distanceToHero` | Move the hero, or put an enemy next to it |
| `meleeHitSeen`, `costOfHit`, `touchButton` | Combat checks and the on-screen buttons |
| `useSaveStore`, `savedRunIn`, `audioOf` | Saves and sound |
| `clearGameCaches()` | Empties Flame's static image caches between tests |
| `BrokenStore` | A save store where every call fails |
| `RecordingAudio` | A silent `GameAudio` that records what it was asked to play |
| `levelEnemySpawns`, `levelBosses`, `lastLevelIndex`, `dungeonCount` | Level facts, so tests don't hard-code them |

## Rules for tests

- **Never weaken a test to get it passing.** If a test fails, either the code
  is wrong or the test pins behaviour that was meant to change. If the
  behaviour was meant to change, update the test on purpose and say so in the
  commit.
- **Write the failing test first for a bug fix.** Run it and see it fail,
  then fix the code.
- **Page tests run on real images.** Image decoding needs real time, which
  is why the page tests are slow.
- **The tests don't see the screen.** They check positions, numbers and
  widgets, not how the game looks. Anything visual also needs a playtest.
