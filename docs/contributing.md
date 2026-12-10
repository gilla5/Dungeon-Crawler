# Contributing

## Who owns what

Combat, progression and saves have an owner on the team. Before you change
anything in these files, describe the change and get the owner's OK.
**Their public interfaces must not change.**

| System | Files |
| --- | --- |
| Combat | `lib/enemies/**`, `lib/player/hero_combat.dart`, `lib/player/hero_player.dart` |
| Progression | `lib/progression/**` |
| Saves | `lib/save/**` |

Everything else is shared: menus, the game page, the HUD, maps, objects,
effects, audio and settings.

## Ground rules

- **Stay on the locked engine versions.** Bonfire 4.0.0 and Flame 1.38.2. No
  engine upgrades. Check engine behaviour against their source (see
  [Getting started](getting-started.md#engine-source)).
- **Add no new dependencies** unless the team agrees.
- **Keep rules testable.** Put game rules in plain Dart classes and keep
  Bonfire components to wiring and drawing (see
  [Architecture](architecture.md)). Don't add layers that only pass calls
  through.
- **Handle failures at the edges.** Save and audio failures are caught where
  the game meets the device, and the game goes on. Don't hide failures
  anywhere else.
- **Comments explain why.** Most of the code has doc comments that give the
  reason for a number or a rule. Keep them true when you change the code.

## Before you commit

From `dungeon_crawlers/`:

```bash
flutter analyze --no-pub        # No issues found
flutter test --no-pub           # all pass
dart format --output=none --set-exit-if-changed lib test
```

## Commits

- **One change per commit**, with a short message that says what the game
  does differently, for example "Strike a hero on a floor trap with that trap
  alone".
- **Keep formatting separate.** If `dart format` changes files you didn't
  touch, commit that on its own.
- **Stage files by name.** Don't use `git add -A`. Leave out the five
  generated plugin files listed in
  [Getting started](getting-started.md#files-to-leave-alone).
- **No AI co-author lines.** Don't add `Co-Authored-By` lines for AI
  assistants to commit messages.

## Branches

- `main` is the shared branch.
- `finish-game` is where the bug-fix, refactor and Vault Keeper work was done.
  It is level with `main` at `7dc9017`.

`main` was rewritten on 2026-12-10 to remove co-author lines from old commit
messages. If your clone has older history, reset to the new one:

```bash
git fetch origin
git reset --hard origin/main     # only if you have no local work to keep
```

If you have unpushed work, rebase it onto `origin/main` instead.
