# Overnight log

Branch `finish-game`, started 2026-12-07 from `origin/main` at `8e810c1`.
The morning report goes at the top of this file when the work is finished.
Until then this is a working log.

## Where this stopped (2026-12-09, at your "stop for night")

Steps 1 to 6 are committed and pushed; the last commit that passed my own
gate is `949adf0` (analyze clean, 645 tests, debug APK built).

**Step 7 (pause menu and audio) is written but NOT committed.** It is in
the working tree. What I saw and did not see:

- Its implementer reported analyze clean, 774 tests passing and the debug
  APK building with the `audioplayers` plugin. That is the implementer's
  run, not mine.
- My own gate was stopped part-way when you said stop: `flutter analyze`
  had passed ("No issues found"); `flutter test` and the build had not
  finished. So I have not seen step 7's tests or build pass myself.
- Two independent reviews of step 7 had started and were stopped before
  reporting. Step 7 is unreviewed.

To pick it up: from `dungeon_crawlers` run `flutter analyze`,
`flutter test` and `flutter build apk --debug`; review the uncommitted
change; then commit. To throw it away instead: `git checkout -- .` and
delete the untracked files `git status` lists under `dungeon_crawlers/`
(leave `.vscode/` and `AUDIT.md`).

What the uncommitted step 7 contains: `audioplayers: ^6.8.1` in
`pubspec.yaml`; ten generated WAV files in `assets/audio/` and their
generator `tool/gen_sfx.py`; `lib/audio/` (sound rules in plain Dart, and
one file that talks to the plugin); `lib/hud/pause_menu.dart`; a PAUSE
button, Android back and Escape opening the pause menu, and pausing when
the app is sent to the background; sounds wired to attacks, hits, deaths,
pickups, level-ups, the boss slam, victory and defeat; a sample sound when
a volume slider is released. It edits two tests from step 6 in
`test/game_page_save_test.dart`, because they pinned "system back leaves
the dungeon", which the pause menu changes on purpose.

Step 8 (README) is not started in the repo. The morning report is not
written. Nothing has been played or heard.

## Status

| # | Step | State |
| --- | --- | --- |
| 1 | Baseline | Done |
| 2 | Touch controls | Done |
| 3 | Enemies | Done |
| 4 | Boss | Done |
| 5 | Progression | Done |
| 6 | Saving | Done |
| 7 | Pause menu and audio | Written, not committed, not reviewed |
| 8 | README | Not started |

## Decisions

### D1. Branched from `origin/main`, not from `josh/demo-build`

You were checked out on `josh/demo-build` (local only, 32 commits ahead of
main) when this started. That branch already has a split `main.dart`, touch
buttons and a Forge Warden boss. The brief says "create branch finish-game
from the latest main" and describes main at `8e810c1`, so I did exactly that.
`git fetch` showed `origin/main` is still `8e810c1`.

What this means for you: `finish-game` and `josh/demo-build` both add touch
buttons and a boss, separately. They will not merge cleanly. `josh/demo-build`
and `refactor/audit-cleanup` are untouched. I read them for reference only,
apart from D2.

`git checkout -b finish-game origin/main` set the new branch to track
`origin/main`. I removed that upstream straight away so a bare `git push`
can never go to main.

### D2. Cherry-picked your 14 audited bug fixes from `refactor/audit-cleanup`

The brief says to fix anything already broken before adding features.
`AUDIT.md` (untracked, in the repo root) lists 13 behaviour bugs in main, and
`refactor/audit-cleanup` holds a tested fix for each, made directly on top of
`8e810c1` before any refactor. I cherry-picked those 14 commits with `-x`
(`2d87b6f` through `331118a`); all applied without conflict. They matter for
this work: B10 (hero jams on wall seams) and B6 (defend blocks nothing at full
health) would make fighting enemies miserable, and B1 (joystick toggle
restarts the level) would respawn every enemy.

I did not take the refactor commits after them (`9bcaaf4` onward), because the
brief says no rewrite of `main.dart`. B13 (retry in level one keeps the potion)
was fixed after the refactor, so I re-made that two-line fix in `main.dart`
with its own test, which I saw fail without the fix and pass with it.

These fixes were local-only before; pushing `finish-game` publishes them. If
you did not want that, the branch can be deleted from the remote; main is
untouched.

### D3. Working tree

Seven generated plugin files showed as modified at the start. `git diff`
shows no content change (line endings only). I left them alone and never
stage them. `.vscode/` and `AUDIT.md` are untracked and stay that way.

### D4. How the work is being done

Each feature goes through the same loop: one agent implements it with tests,
three read-only reviewers look at the uncommitted change from different
angles (Bonfire API correctness, the player's experience, tests and your
limits), a skeptic tries to refute each finding, and the confirmed ones are
fixed. Then I run `flutter analyze`, `flutter test` and
`flutter build apk --debug` myself, read the diff, and only then commit and
push. Agents are not allowed to commit, change branches or edit this log.

Before any feature work, seven read-only research agents read the Bonfire
4.0.0 source in the pub cache, both map files, the sprite sheets, the current
code and `josh/demo-build`. Their notes are in a temp folder outside the repo
and are not committed. One of them fetched the published `shared_preferences`
and `audioplayers` package archives from pub.dev into that temp folder to read
their APIs. That is the same code `flutter pub get` installs for the two
dependencies you allowed; nothing from it was copied into the repo.

### D5. Design choices that follow from the research

- **Touch buttons are Flutter widgets, not a second Bonfire joystick.** Bonfire
  takes touches through a raw `Listener`, so a Flutter button stacked above the
  game works while another finger holds the stick, and the existing tests that
  count joysticks stay valid.
- **Enemies are placed from code by tile coordinate, not by new map layers.**
  The Molten Depths `map.json` is generated by `tool/generate_molten_depths.py`
  and the Night Vault one is a hand export; a Dart list is testable against the
  map's walkable tiles and leaves both map files alone.
- **Enemies only act while on screen.** Bonfire unmounts wall tiles away from
  the camera, so an enemy that moved off screen would walk through walls.
- **No knockback teleport.** Bonfire's default melee push moves the victim
  instantly and its wall check looks wrong for left and up pushes (read from
  source, not observed), so hits use `withPush: false`.
- **A save is the state at the start of the current dungeon**, the same thing
  TRY AGAIN restores. Saving mid-level would let a player quit and continue to
  farm respawning potions and XP.
- **Audio goes through an interface with a silent default.** Constructing an
  `AudioPlayer` under `flutter test` fails the test in a way `try/catch`
  cannot stop, so the real player is installed only in `main()`.

## Baseline results (step 1)

Flutter 3.47.7, Dart 3.13.5, bonfire 4.0.0, flame 1.38.2.

At `8e810c1`, before any change:

| Command | Result |
| --- | --- |
| `flutter pub get` | OK |
| `flutter analyze` | No issues found |
| `flutter test` | 16 passed |
| `flutter build apk --debug` | Built `app-debug.apk`. Warnings only: AGP 8.11.1 and Kotlin 2.2.20 will soon be unsupported by Flutter |

After the cherry-picks and the B13 fix:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 64 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

## Step 2: touch controls (done)

What was built:

- `lib/hud/touch_action_buttons.dart`: round ATTACK (72 px) and DEFEND (56 px)
  buttons at the bottom right, opposite the joystick. They fire as the finger
  lands, not as it lifts, and show a pressed state. The sword is drawn in code
  because Material has no sword icon.
- They appear with the existing on-screen controls setting (renamed
  ON-SCREEN CONTROLS in the settings dialog) and toggle without restarting the
  level.
- The buttons do nothing while the level loads, while the game is paused,
  after death and after victory.
- The hint pill names touch controls when the buttons are shown and keyboard
  controls when they are hidden (`lib/hud/controls_hint.dart`).
- Right Shift now defends; only Left Shift and F did before.
- The Dark Knight's attack, defend, hurt and death animations now face the way
  the hero faces. Bonfire draws a one-shot animation unmirrored unless told
  otherwise, so a hero facing left turned round to swing. Found in review.

Review: 7 findings raised, 4 confirmed and fixed, 3 rejected as belonging to
step 3 or unreachable. Carried into step 3: defend and attack are timed by
animation callbacks, so moving cancels a block; the four heroes without an
attack sheet have no attack cooldown and show nothing when they attack.

My gate after the fixes:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 92 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

Not verifiable here: two-thumb use on a real touchscreen, whether the button
size and placement feel right, how they sit against a notch. Below 360 px
wide the DEFEND button overlaps the outer edge of the joystick's touch area.

## Step 3: enemies (done)

What was built:

- Three enemy types in `lib/enemies/enemy_type.dart`:

  | Type | Sheet | Life | Damage | Speed | Wind-up | Potion drop | XP |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | Blood Crawler | blood_monster | 40 | 6 | 80 | 0.35 s | 25% | 10 |
  | Vault Sentry | soldier | 60 | 10 | 65 | 0.5 s | 25% | 18 |
  | Orc Brute | orc | 110 | 18 | 50 | 0.8 s | 40% | 35 |

  The demon sheet is kept for the boss.
- `lib/enemies/enemy_brain.dart`: a plain-Dart state machine (idle, chase,
  wind-up, strike, recover, dead). `lib/enemies/dungeon_enemy.dart` is the
  Bonfire body that feeds it distance and time.
- An enemy notices the hero within 5 to 6 tiles while on screen, chases in a
  straight line and slides along walls. Its attack is telegraphed: a red wash
  and a lean back, then a lunge and a slash arc. The strike only lands if the
  hero is still in reach, so stepping away dodges and DEFEND halves it.
- The hero's attack damages enemies in front of it. A hit shows a white flash
  and a damage number, and shoves light enemies back a little (the brute does
  not move). Every enemy carries a small red life bar, which also tells a
  Vault Sentry apart from a Soldier hero.
- A dead enemy fades, stops blocking, and may leave a health potion
  (`lib/enemies/potion_drop.dart`, tested with a loaded `Random`).
- 14 enemies in The Night Vault and 10 in The Molten Depths, placed by tile in
  `lib/enemies/enemy_spawns.dart`, weak near the start and brutes near the
  exit. A test reads each `map.json` and checks every spawn is on open floor.
- Hero combat rules moved to `lib/player/hero_combat.dart`: a 0.45 s attack
  cooldown for every hero (four of the five had none), and a 0.6 s block that
  no longer ends when the hero moves. The four heroes without attack sheets
  now show a slash arc when they attack; every hero is tinted blue while
  blocking.
- The game widget is built once per level attempt instead of on every HUD
  refresh. The engine pauses under YOU DIED. Android back no longer dismisses
  YOU DIED or VICTORY (found in review: it left a frozen game with no way to
  retry).

Decisions made on the way:

- **A 0.4 s gap after a block before the next one.** Added by the implementer,
  not in your brief. Without it, mashing DEFEND is a permanent 50% damage
  cut. It is one constant, `defendRecovery` in `hero_combat.dart`.
- **Enemy strikes do not use Bonfire's melee hitbox.** The enemy calls the
  hero's life API directly when the wind-up ends and the hero is in reach.
  The lunge is drawn only, so it cannot push the hero or carry the enemy into
  a wall.
- **A hit does not cancel a wind-up.** Otherwise mashing ATTACK would cancel
  every enemy strike.
- **No line of sight and no pathfinding.** Noticing is distance plus being on
  screen. An enemy can notice the hero through a wall and then press against
  it, and can get stuck behind a corner.

Known weakness: the hero (108 px/s) is faster than every enemy, so a player
can run past them. The Night Vault exit is not locked. Step 4 locks the Molten
Depths exit behind the boss and step 5 makes skipped fights cost levels.

Review: 9 findings raised, 8 confirmed and fixed, 1 rejected.

My gate after the fixes:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 205 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

Not verifiable here: whether the telegraph is readable at phone zoom, whether
the numbers are fun, frame rate with 14 enemies, enemies stuck on corners.
The balance estimates in the implementer's report are arithmetic, not play.

## Step 4: boss (done)

What was built:

- **The Forge Warden**, in the Molten Depths forge room in front of the exit.
  It uses the demon sheet at 2.6 times enemy size. Numbers are in
  `lib/enemies/boss_type.dart`: 480 life, speed 62 (84 enraged), strike 20,
  slam 25, 150 XP for step 5.
- `lib/enemies/boss_brain.dart`: a plain-Dart, deterministic state machine
  (idle, chase, wind-up, strike, slam warning, recover, dead).
  `lib/enemies/dungeon_boss.dart` is the Bonfire body.
- Two attacks. A **strike** with a 0.7 s wind-up, like the enemies' but
  harder. A **ground slam**: the boss stops, a ring grows on the floor for
  1.0 s, then everything inside a 72 px radius takes 25 and the camera
  shakes. Walking out of the ring avoids it; DEFEND halves it. The first slam
  comes 3 s into the fight, then every 6 s.
- **Phase two at half life**, once: the boss turns orange, moves and recovers
  faster, slams every 3.5 s, and two Blood Crawlers appear by the room's
  entrance. The HUD bar shows ENRAGED.
- **HUD boss bar** (`lib/hud/boss_health_bar.dart`): name and bar, top right
  on a wide screen, top centre under the health panel on a narrow one. It
  appears when the boss notices the hero or is hit and goes when the boss
  dies, on TRY AGAIN and on leaving the level. It listens to its own notifier,
  so a hit on the boss does not rebuild the page.
- **Locked exit** (`lib/objects/level_exit.dart`): while the boss lives the
  Molten Depths exit is drawn barred and red, does not end the level, and
  says "The exit is sealed. Defeat the Forge Warden." at most once every 3 s.
  When the boss dies the exit flashes and opens, a message says so, and the
  boss leaves a health potion.
- The boss never leaves the forge room and does not follow into the corridor.
- TRY AGAIN brings back a full-life boss, a locked exit and a hidden bar.

Decisions made on the way:

- **The two Orc Brute guards in the forge room were removed** from
  `enemy_spawns.dart`. With them the hero met the boss and two brutes at the
  door. Their two tiles are now where the phase-two Blood Crawlers appear, so
  the room gets harder as the fight goes on. The Molten Depths has 8 ordinary
  enemies now, not 10. No test needed changing for this.
- **The boss is its own class, not a `DungeonEnemy`.** Existing tests and the
  page count the level's enemies by that type, and the boss must not be one
  of them.
- **Its body is smaller than its picture.** It collides as 28x24 px so it can
  pass between the room's pillars, but the hero's blows land on a 44x40 px
  box that matches what is drawn.
- **It walks round pillars and braziers** (`lib/enemies/detour.dart`, plain
  Dart, tested). Without this a hero behind a pillar could hit the boss
  for ever: it walked straight at the hero and stopped against the stone, out
  of its own reach. Enemies from step 3 still have no such logic.
- **It holds back from the door while the hero is outside the room.** Found
  by all three reviewers: a boss standing at its doorway could be killed from
  the corridor without ever striking back, and it blocked the only way in.
  It now stays four tiles up the room until the hero comes in. A test swings
  eight real blows from the doorway and checks the boss's life is untouched.
- **It wakes when the hero is within reach of it, even if it is off screen.**
  Zoomed in on a wide phone the hero could hit a boss just past the top of
  the screen that did not count as awake.
- **A camera shake of its own** (`lib/effects/camera_shake.dart`), not
  Bonfire's: Bonfire's puts the camera back where the shake began, which
  jumps the view when the hero is moving.
- **The lock is on walking onto the exit, not on the exit callback.** An
  existing test calls `LevelExit.onExit()` directly and expects VICTORY; it
  still does, unchanged.

Balance is arithmetic, not play. 480 life is 20 blows for the Dark Knight,
24 for the weakest hero, 14 with the Ember Blade. A hero who stands still
and swings without a weapon loses (about 105 damage taken in the 8.8 s it
takes). With the Ember Blade the same hero wins with about 65 life lost. A
reviewer called that too easy; the skeptic rejected it as inside the numbers
you suggested, and I left it. It is the first thing to check by playing.

Review: 8 findings raised, 7 confirmed and fixed, 1 rejected.

My gate after the fixes:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 327 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

Not verifiable here: whether the fight is fair or fun, whether the warning
ring and tints read at phone size, whether the sidestep round a pillar looks
natural, the bar's position against a notch, frame rate during a slam. In
the tests the boss is killed by two real blows and the rest of its life is
removed directly; no test plays out a whole fight.

Left as it was: ordinary enemies still only wake while on screen, so the
zoomed-in gap fixed for the boss still exists for them.

## Step 5: progression (done)

What was built:

- `lib/progression/hero_progress.dart`: the rules, in plain Dart. Going from
  level L to L+1 costs 50 x L XP (50, 100, 150 and so on). Each level adds
  10 max life and 2 damage. The cap is level 8.
- Every kill gives its XP: Blood Crawler 10, Vault Sentry 18, Orc Brute 35,
  the boss 150, and the boss's two summoned crawlers 10 each.
- On a level-up the hero's maximum life and damage rise at once, the hero
  glows gold with a ring from the feet, and the HUD says
  "Level N! Life and damage up".
- HUD: "LV n" under the life count and a thin gold XP bar under the health
  bar (`lib/hud/xp_bar.dart`). The inventory panel shows the level and
  "XP: a of b to level n".
- Progress carries from The Night Vault into The Molten Depths. TRY AGAIN
  puts level and XP back to what they were when the level began, the same
  as the inventory, so dying cannot be used to collect the same XP twice.
- `GamePage` takes an optional `startingProgress`, ready for step 6.

Decisions made on the way:

- **A level-up adds 10 to current life, not a full heal.** A wounded hero
  stays as wounded as before; a level gained in the middle of the boss
  fight is worth half a boss strike, not a reset.
- **No XP numbers on the HUD, only a bar.** Existing tests expect a life
  string such as `0/100` to appear exactly once, and a kill's message
  ("Orc Brute defeated") is pinned by tests too, so a kill shows as the bar
  moving. The numbers are in the inventory panel.
- **At the cap XP stops counting** and the panel says "XP: MAX". One run
  cannot reach the cap; the most is level 5.
- **Enemy kills are now ignored if they come from a game that has been
  replaced** (after TRY AGAIN or a level change), as the boss's already were.
- **After the boss dies the HUD says the exit is open first, then the
  level-up.** A message shown in between (the boss's potion being picked
  up) delays the level-up line and no longer drops it. TRY AGAIN clears the
  message line. Found in review.
- **Two expectations in `test/game_page_boss_test.dart` were changed**, both
  for the same reason: the tests kill the boss and then check the hero's
  life, and that kill is now worth two levels, which is 20 life. `before`
  became `before + 20` and `100` became `120`. Both still prove what they
  were written to prove (the slam did not land; walking through the body
  cost nothing). No other existing test was edited.

Balance is arithmetic, not play. There are 271 XP in The Night Vault, 154
in The Molten Depths before the boss, 20 from the boss's crawlers and 150
from the boss. A player who fights everything is level 3 leaving the Night
Vault and level 4 (130 life, +6 damage) on reaching the Forge Warden. A
player who runs past everything arrives at level 1. At level 4 a Dark
Knight who stands still and swings without a weapon now wins, losing about
85 of 130 life; at level 1 the same hero dies.

Review: 6 findings raised, 5 confirmed and fixed, 1 rejected. All were low
severity. The review was interrupted by the usage limit and resumed; see
Open problems.

My gate after the fixes:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 438 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

The test run now takes about five minutes on this machine, up from under
two after step 4.

Not verifiable here: whether the curve feels right, whether the 3 px XP bar
and the small "LV n" are readable on a phone, whether a kill's XP is
noticed without a number, and whether the health panel clears the FPS
counter at 360 px wide in the real font. The layout test at that width only
proves this step added no width to the panel.

## Step 6: saving (done)

What was built:

- **Dependency:** `shared_preferences: ^2.5.6`. `flutter pub get` rewrote
  three tracked generated plugin files (`windows/` and `linux/`
  `generated_plugins.cmake`, `macos/.../GeneratedPluginRegistrant.swift`);
  they are committed with this step. Nothing under `android/` changed. The
  Android build compiles the plugin's native part without the fallback pin
  I had ready.
- **Settings are saved** when you press SAVE & CLOSE in the settings dialog
  (including after RESET) and loaded in `main()` before the first frame,
  with a 2 s limit so a slow store cannot hold up the start.
- **The run is saved** as it stood when the current dungeon began: hero,
  dungeon, potions, weapons, equipped weapon, level and XP. It is written
  when a dungeon starts from the menus and when the run reaches the next
  dungeon, and deleted on VICTORY. Dying, TRY AGAIN and quitting to the menu
  leave it alone.
- **CONTINUE on the start screen**, above PLAY, with a line saying what it
  continues, for example "Dark Knight · The Molten Depths · LV 3". Its space is
  always reserved, so PLAY does not move when the save has been read. It
  shows only for a save the game can run.
- **"Start a new run?"** is asked when ENTER THE DUNGEON is pressed and a
  saved run exists. The old save is replaced only when the new run starts.
- The format is plain Dart in `lib/save/` (`run_save.dart`,
  `settings_save.dart`): one JSON string per key, each with a version
  number, heroes and items by stable id. Only `prefs_save_store.dart`
  imports the plugin.

Decisions made on the way:

- **What a broken save does.** Not JSON, a different version, an unknown
  hero or a dungeon that does not exist: no CONTINUE. Anything else is
  repaired: potions clamped to 0..99, level to 1..8, XP to less than the
  next level costs (loading can never grant a level), unknown weapons
  dropped. Settings outside their slider ranges are clamped; an unknown
  field takes its default.
- **One extra dev dependency, for tests only:**
  `shared_preferences_platform_interface`. It is already installed as part
  of `shared_preferences`; naming it lets the tests of the one file that
  talks to the plugin use the plugin's own in-memory fake. Your brief asks
  for a logged reason for any dependency beyond the two allowed, and this
  is it. Delete the line and `test/save_store_test.dart` and
  `test/main_startup_test.dart` stop compiling; nothing else depends on it.
- **`GameSettings` moved to `lib/settings/game_settings_model.dart`** so the
  save format does not import Flutter. `game_settings.dart` re-exports it;
  no existing import changed.
- **The start screen and the hero selection screen got landscape layouts.**
  Four buttons did not fit the start screen at 640x360. On the hero
  selection screen ENTER THE DUNGEON was already partly cut off at 640x360
  before this work (a 32 px overflow); review flagged it because the new
  "Start a new run?" question sits behind that button, and it was fixed.
  Portrait and tablet layouts are pixel-identical to before (pinned by
  tests). This is more change to `main.dart` than the feature strictly
  needed; I kept it because the alternative was shipping a Continue flow
  that could not be reached in landscape.
- **The "Leave dungeon?" text changed** from "Your current progress in this
  run will be lost" to "The run is saved as you entered this dungeon. What
  you have done in it since will be lost." The old text was no longer true.
- **Writes are sent one at a time, in order,** so an older dungeon's save
  cannot land on top of a newer one. A read that fails is asked again, not
  remembered as "no save" (found in review: one failed read would have
  hidden CONTINUE and let a new run overwrite the save unasked).

Known gaps, not fixed:

- If reading the saved run fails for the whole session, CONTINUE stays
  hidden and a new run replaces the stored one without asking.
- If the settings read at start throws (not merely slow), the game starts on
  defaults and the next SAVE & CLOSE overwrites the stored settings.
- A write given up on after 5 s could still land later, on top of a newer
  one.
- The sliders in the settings dialog only take effect on SAVE & CLOSE. That
  is how the dialog already worked.

Review: 7 findings raised, all confirmed and fixed (three were the same
defect). No existing test file was edited; the shared test harness was only
added to.

My gate after the fixes:

| Command | Result |
| --- | --- |
| `flutter analyze` | No issues found |
| `flutter test` | 645 passed |
| `flutter build apk --debug` | Built `app-debug.apk` |

Not verifiable here, and the part of this step I trust least until you try
it: **that a save really survives closing and reopening the app on
Android.** Every test runs against an in-memory store or the plugin's
in-memory fake; nothing here has written to a real device. Also unchecked:
a `--release` build (the Android side of this plugin had a release-only
startup bug fixed in an earlier version than the one installed), how long
the settings read takes on a cold start, and how the new landscape layouts
look in the real font.

## Open problems

- **The run stopped for several hours.** The first boss attempt hit the
  account's 5-hour usage limit about 20 minutes in, before its implementer
  had reported. Work resumed on 2026-12-08 when you sent "start again". The
  partial boss code left in the working tree analysed clean and passed 264
  tests, so the boss step was restarted on top of it with instructions to
  read it critically and finish it, not from scratch.
- **The usage limit was hit a second time**, during the review of step 5.
  The implementation had finished; one of three reviewers and three checks
  of findings had not. I resumed the same run, which reused the finished
  work and ran only the missing parts.
- **Step 6 was interrupted too**, by the session ending while its implementer
  was working. The save system it left in the working tree was finished by
  a second run told to check it file by file; that run kept it as sound.
