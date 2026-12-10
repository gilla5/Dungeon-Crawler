# Saves

The game keeps two things between sessions: the **settings** and the **run in
progress**. Every save and load goes through `GameSaves`
(`lib/save/game_saves.dart`).

## Where saves are kept

`PrefsSaveStore` keeps saves in the device's preferences through the
shared_preferences plugin. It is the only file that imports the plugin, and
only `main` creates one. The tests use an in-memory store, so they never
touch the real one.

| Key | Holds |
| --- | --- |
| `save.settings` | The settings, as JSON |
| `save.run` | The run in progress, as JSON. It is removed when the run is won. |

## Rules

- **Saving never stops the game.** A failed write is lost. A read that can't
  be done, or takes longer than 2 seconds, counts as no save. A later write
  doesn't wait more than 5 seconds for an earlier one to finish.
- **Writes happen in order.** Writes go to the store one at a time, in the
  order they were asked for. While a write is in progress, the game keeps
  only the newest waiting value for each key. An old save can never land on
  top of a newer one.
- **A failed read does not wipe a save.** If reading the run fails, the game
  asks again next time. It does not treat the failure as "nothing saved",
  which would let a new run overwrite the real one.

## When the run is saved

`GamePage` saves a `RunCheckpoint`: the hero, the dungeon's place in the
level list, the inventory, and the level and XP.

| When | What is saved |
| --- | --- |
| A dungeon begins | The state the hero entered with, which is what TRY AGAIN restores |
| Items, level or XP change | The state as it is now, so closing the app loses nothing |
| The hero dies | The state from when the dungeon began again |
| The run is won | Nothing. The save is removed. |

The dungeon itself is not saved. CONTINUE starts at the entrance with every
enemy and item back in place. See [Known issues](known-issues.md) for what
that allows.

## Formats

Both documents are JSON objects with a `version` field. Each format accepts
only its own version. A document with any other version is ignored.

**Run** (`lib/save/run_save.dart`)

```json
{"version": 1, "hero": "dark_knight", "dungeon": 1, "potions": 2,
 "weapons": ["ember_blade"], "equipped": "ember_blade",
 "level": 3, "xp": 40}
```

- The save is dropped if it isn't JSON or isn't an object, has an unknown
  version, or names a hero or dungeon that doesn't exist.
- If only the hero's belongings are wrong, the save is repaired and kept:
  - potions and the level are brought within their limits
  - XP is limited to what the level can hold
  - unknown or repeated weapons are dropped
  - a weapon the hero doesn't carry is unequipped
  - a missing field counts as a new hero's value (none, or level 1)

**Settings** (`lib/save/settings_save.dart`)

```json
{"version": 1, "masterVolume": 0.8, "sfxVolume": 0.8,
 "brightness": 0.6, "joystickSensitivity": 1.0, "cameraZoom": 1.0,
 "showVirtualJoystick": true, "showHints": true, "showFps": false,
 "visualPreset": "normal"}
```

Each field is checked separately, so one bad value doesn't lose the rest.
Numbers outside a slider's range are moved to the nearest allowed value.
Missing or wrong values fall back to their defaults. The visual preset is
saved by its id (`normal`, `moody_dark`, `sepia_vintage`, `high_contrast`),
not by the name the dialog shows.

## Changing a format

- **Ids never change.** Saves refer to heroes, weapons and visual presets by
  id, so their display names can be reworded freely.
- **Raise the version** when a field changes meaning or the dungeons change
  order. Old saves will then be ignored rather than misread.
- **New dungeons go at the end of `dungeonLevels`.** New weapons go in
  `saveableWeapons`.
