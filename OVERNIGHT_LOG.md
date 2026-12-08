# Overnight log

Branch `finish-game`, started 2026-12-07 from `origin/main` at `8e810c1`.
The morning report goes at the top of this file when the work is finished.
Until then this is a working log.

## Status

| # | Step | State |
| --- | --- | --- |
| 1 | Baseline | Done |
| 2 | Touch controls | Not started |
| 3 | Enemies | Not started |
| 4 | Boss | Not started |
| 5 | Progression | Not started |
| 6 | Saving | Not started |
| 7 | Pause menu and audio | Not started |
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

## Open problems

None yet.
