# Architecture

This page explains how the code is laid out and how a run moves through it.
All paths are relative to `dungeon_crawlers/`.

## The main idea: rules apart from the engine

Most game rules live in plain Dart classes with no Bonfire in them. They take
numbers, return numbers, and keep their own timers, which the component that
owns them advances each frame. Because of that, the tests can check the
rules quickly, frame by frame, without running a game.

The Bonfire components are thin by comparison. Each one reads the world (how
far away the hero is, what it touches), asks its rules what to do, and draws
the answer.

| Rules (plain Dart) | Driven by (Bonfire component) |
| --- | --- |
| `EnemyBrain`, `EnemyType`, `Detour` | `DungeonEnemy` |
| `BossBrain`, `BossType`, `BossArena` | `DungeonBoss` |
| `HeroCombat`, `HeroProgress` | `HeroPlayer` |
| `Inventory` | `GamePage`, `InventoryPanel` |
| `HudMessages` | `GamePage`, `HudMessageLine` |
| `RunSave`, `SettingsSave`, `GameSaves` | `GamePage`, `GameSettingsController` |
| `SoundMix`, `SoundRateLimit`, `GameSounds` | `AudioplayersGameAudio` |

Keep it that way when you add something. Put the rule where a unit test can
reach it, and keep the component to wiring and drawing.

## Folder map

| Folder | What is in it |
| --- | --- |
| `lib/main.dart` | Startup: makes the saves and the audio, loads the settings, shows `StartScreen`. Re-exports the screens. |
| `lib/menu/` | Start screen, CONTINUE button, dungeon choice, hero choice, character gallery |
| `lib/game/` | `GamePage`, which runs a whole run, and `dungeon_levels.dart`, the list of levels in play order |
| `lib/player/` | The hero: `HeroPlayer` (component), `HeroCombat` (attack and block timing), `PlayableCharacter` (the five heroes), and wall and tile-seam collision helpers |
| `lib/enemies/` | Enemy and boss kinds, their brains, components, spawn lists, potion drops and the boss status for the HUD |
| `lib/progression/` | `HeroProgress`: levels, XP and what each level adds |
| `lib/inventory/` | Items, the `Inventory` and its panel |
| `lib/objects/` | Map objects: item pickups, the level exit, spike and toxic traps, lava vents |
| `lib/maps/` | Builders for the two maps and the shared tile size (`dungeonTileSize = 24`) |
| `lib/hud/` | Everything drawn over the game: top bar, health panel, XP bar, boss bar, message line, controls hint, touch buttons, pause menu, FPS counter |
| `lib/effects/` | Drawing-only effects: sword slash, slam ring, camera shake, hit feedback |
| `lib/audio/` | The `Sfx` list, the `GameSounds` front end, the audioplayers back end, volume mixing, rate limits and pausing in the background |
| `lib/save/` | Save store, the run and settings formats, and `GameSaves`, which every save goes through |
| `lib/settings/` | The settings model, its controller, the settings dialog and the visual presets |
| `lib/ui/` | Shared colours (`GameColors`) and the dialog border shape |
| `assets/` | Sprites, maps and sounds. Each asset folder is listed in `pubspec.yaml`. |
| `tool/` | Python scripts that generate The Molten Depths and the sounds |
| `test/` | The test suite. See [Testing](testing.md). |

## Shared objects

There are three app-wide objects. Each one is set up once:

- `gameSaves` (in `save/game_saves.dart`) is set in `main` to
  `GameSaves(PrefsSaveStore())`.
- `gameSounds` (in `audio/game_audio.dart`) starts silent. `main` replaces it
  with the device's audio.
- `GameSettingsController.instance` holds the current settings and saves them
  when they change.

Tests never run `main`, so they never touch the device's storage or audio.
Instead, they put fakes in these objects.

## From the start screen to a run

```text
main()
 └─ StartScreen ── CONTINUE ─────────────────────────┐
     └─ PLAY → MapSelectionScreen                    │
               └─ CharacterSelectionScreen(levelIndex)
                   └─ START → GamePage(character, levelIndex,
                                       startingProgress, startingInventory)
```

A new run starts with level 1, no XP and nothing carried. CONTINUE reads the
saved `RunCheckpoint` and passes its dungeon, progress and inventory to
`GamePage`.

## GamePage: one run

`lib/game/game_page.dart` owns everything that lasts for a whole run:

- the `Inventory` and `HeroProgress`, which carry over from one level to the
  next
- the level index, and **snapshots** of inventory and progress taken as each
  level begins
- whether the hero is dead and whether the run is won
- the HUD message queue and the boss's status

For each **level attempt**, it builds one `BonfireWidget` with the map, the
hero, the enemy list and the boss. It builds that widget once and reuses it
on every rebuild, because Bonfire only reads the first widget it is given.
The page drops the widget only when the level changes or is retried.

The main events:

| Event | What the page does |
| --- | --- |
| Level starts | Saves the run (`_saveRun`). The save is the state TRY AGAIN goes back to. |
| Pickup, kill, level-up, potion | Updates the inventory or progress, shows a HUD message, and saves the run as it stands (`_saveRunAsItStands`). |
| Boss notices the hero | Shows the boss bar. |
| Hero steps on a locked exit | Shows "The exit is sealed. Defeat the …". |
| Boss dies | Unlocks the exit and gives the boss's XP. |
| Exit, not the last level | Takes new snapshots, moves to the next level with life refilled, and saves. |
| Exit, last level | Shows VICTORY, clears the save and pauses the engine. |
| Hero dies | Shows YOU DIED and resets the save to the level-start snapshot. TRY AGAIN restores the snapshots and rebuilds the level. |

The on-screen joystick and the camera zoom can change mid-game. Those changes
reach the running game through `_applyLiveSettings`, because Bonfire reads its
widget's arguments only once. Brightness and the visual style are colour
filters the page draws over the game. The settings controller passes volume changes to
`gameSounds.applySettings`. The camera shows 16 tiles across the longer side of the
screen, times the zoom setting. The zoom is recalculated whenever the screen
size changes.

## Maps

Both maps are SpriteFusion JSON files, loaded with Bonfire's
`WorldMapBySpritefusion`. A tile is 24 pixels.

- A layer whose name matches a key in the map's `objectsBuilder` becomes game
  objects and is not drawn as tiles. The names must match exactly:
  - The Night Vault: `SpikeTraps`, `ToxicTraps`, `Exit`, `Potions`
  - The Molten Depths: `Vents`, `Exit`, `Potions`, `Weapons`
- `Props` is solid furniture. `WallDecor` (torches, banners) has no collider.
  In The Molten Depths, lava is a solid layer.
- Enemies are **not** placed from map layers. They come from the lists in
  `lib/enemies/enemy_spawns.dart` (tile coordinates, in the order the player
  meets them). A boss's position and room are in its `BossType`. Tests check
  every spawn against the map files.

## Enemies and bosses

`EnemyBrain` is a small state machine: idle, chase, wind up, strike, recover,
dead. Enemies walk straight at the hero and give up the chase when the hero
gets far enough away. When a body is stuck against something, such as a
pillar, `Detour` makes it step sideways for a moment. There is no real
pathfinding.

`BossBrain` adds the ground slam and the rage at half life. The rage calls in
the boss's helpers once. `BossArena` keeps the boss inside its room and
decides when a hero counts as being in the fight. Nothing in either brain is
random, so players can learn the rhythm.

Neither enemies nor bosses have attack art. The components show wind-ups,
strikes and hits with tints, leans and lunges, plus `SlashEffect` and
`SlamEffect`.

## Recipes

### Add an enemy kind

1. Add a `const EnemyType` to `lib/enemies/enemy_type.dart` and to
   `enemyTypes`.
2. Place it in a spawn list in `enemy_spawns.dart`.
3. Add its XP to the totals in `HeroProgress`'s doc comment, and update
   `test/progression_balance_test.dart`. The balance tests add up every XP
   reward in the game and will fail until you do.

### Add a boss to a level

Add a `const BossType` with its room, spawn point and helpers, and set
`boss:` on the level in `dungeon_levels.dart`. The page handles the rest: the
locked exit, the bar, the messages and the XP. Look at `vaultKeeper` for a
complete example, including its tests in `boss_type_test.dart` and
`boss_brain_test.dart`.

### Add a level

1. Add the map JSON under `assets/images/<name>/` and list the folder in
   `pubspec.yaml`.
2. Write a `build<Name>Map` function like the two in `lib/maps/`.
3. Add a `DungeonLevel` to `dungeonLevels`, in play order.

Saves store a dungeon by its place in that list, so **add new levels at the
end**. Inserting one earlier would move existing saves to the wrong dungeon.

### Add a hero, item or weapon

Give it an `id` that never changes. Saves use these ids. A new weapon must
also go in `saveableWeapons` in `lib/save/run_checkpoint.dart`. If it isn't
there, the game drops it from the save when the save is read.
