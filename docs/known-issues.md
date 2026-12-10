# Known issues

These are open as of commit `7dc9017` (2026-12-10). Each one needs a decision,
a playtest or a small cleanup. None of them crashes the game or loses a save.

## Waiting on a decision

### Quit and CONTINUE gives a dungeon's loot and XP again

The game saves your items, level and XP whenever they change. CONTINUE then
rebuilds the dungeon with all of its enemies and items back. That means you
can collect the potions in a dungeon, quit, continue and collect them again,
and do the same with XP from kills. TRY AGAIN does not allow this, because it
rolls back to the dungeon's start, but quitting does not roll back.

There are two ways to fix it: save only when a dungeon begins (closing the
app would then lose progress made inside a dungeon), or save the state of the
dungeon itself (a new feature). This one belongs to the saves owner. See
`lib/save/run_checkpoint.dart`.

### SPD and DEF do nothing

The hero screens show SPD and DEF bars, but no code uses those stats. Every
hero walks at 108 px/s and takes the same damage. Making them work would
change game balance, so it needs a design decision from the combat owner.
Until then, the Orc (SPD 2) is no slower than the Demon (SPD 5).

### Leftover controls in the hero's input handling

- The **J** key plays the Dark Knight's jump animation. It does nothing in the
  game, other heroes ignore it, and no hint mentions it.
- `HeroPlayer` still checks for joystick action ids 1, 2 and 3, but the game
  has no joystick action buttons. The touch buttons call `execAttack` and
  `execDefend` directly.

Both can be removed if no one plans to use them. The combat owner decides.

## Needs a playtest

The automated tests check numbers and positions. They can't tell whether
something looks or feels right. These items need someone to play them:

- **The Vault Keeper fight.** Check that it is winnable at level 1, that the
  slam warning is readable, that the hero isn't trapped between pillars, and
  that the helpers arrive at the right moment.
- **Floor traps.** Standing on one trap should cost 5 life per hit, not 10
  or 15. Walking along a row of traps should feel fair.
- **Window resizing (Windows).** After you resize or maximise the window, the
  view should still show about 16 tiles across.
- **The Night Vault without its hall enemies.** The great hall used to have
  two sentries and two brutes. Now the Keeper calls in the sentries, and one
  brute has moved to the trap room on row 75.

## Design limits

- **Enemies have no pathfinding.** They walk straight at the hero and step
  sideways when they are stuck. They can still get stuck behind a long wall.
- **A save store that fails to read for a whole session** may let the next
  save overwrite the stored run or settings. The game asks again after each
  failed read, so this needs the store to fail every time.

## Cleanup

| Item | Notes |
| --- | --- |
| Unused images, all bundled with the app | `assets/images/player/knight.png` (with its `pubspec.yaml` entry), `knight/attack_2.png`, `knight/attack_3.png`, `knight/metadata.json`, `night_vault/props/decor.png` (with its `pubspec.yaml` entry), and `night_vault/traps/toxic_green_frame_02.png` to `_07.png` |
| Unused images, not bundled | `assets/images/knight/Idle/` (14 files) |
| `.DS_Store` | A macOS file tracked at the repo root. Remove it and add it to `.gitignore`. |
| Generated plugin files | Five files always show as changed after Flutter commands (see [Getting started](getting-started.md#files-to-leave-alone)). A `.gitattributes` rule fixing their line endings would stop this. |
| `.idea/` | IDE settings are tracked, including `caches/deviceStreaming.xml`. |

Before deleting any image, check that no one is keeping it for future art.
