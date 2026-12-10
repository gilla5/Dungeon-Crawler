# Dungeon Crawlers documentation

Dungeon Crawlers is a top-down dungeon crawler built with Flutter and the
Bonfire game engine. You choose a hero and fight through two dungeons, The
Night Vault and The Molten Depths. Each dungeon ends with a boss that keeps
the exit locked until it dies. Your hero gains levels and finds potions and a
weapon along the way, and the game saves your run as you play.

The Flutter project lives in [`dungeon_crawlers/`](../dungeon_crawlers).
These docs sit at the repo root so they cover the whole project.

## Contents

| Document | Read it if you want to |
| --- | --- |
| [How to play](how-to-play.md) | play the game: menus, controls, heroes, dungeons, enemies, items, saving |
| [Getting started](getting-started.md) | set up a machine, run the game, build it, run the checks |
| [Architecture](architecture.md) | find your way around the code and see how a run works |
| [Game data](game-data.md) | look up the numbers: stats, damage, XP, hazards |
| [Saves](saves.md) | learn what is saved, when, and in what format |
| [Testing](testing.md) | run the tests, or write new ones |
| [Contributing](contributing.md) | change the code: who owns what, and the rules for commits |
| [Known issues](known-issues.md) | see what is unfinished, undecided or not yet playtested |

## At a glance

- **Engine:** Flutter 3.47.7 (Dart 3.13.5), bonfire 4.0.0, flame 1.38.2
- **Other packages:** shared_preferences (saves), audioplayers (sound)
- **Platforms:** the project has Android, iOS, Windows, macOS, Linux and web
  folders. It is developed on Windows and tried on the Android emulator.
- **Content:** 5 playable heroes, 2 dungeons, 3 enemy kinds, 2 bosses,
  2 item kinds, 3 kinds of floor hazard
- **Tests:** 887 automated tests, all passing at commit `7dc9017`
