# Getting started

## What you need

| Tool | Version | Notes |
| --- | --- | --- |
| Flutter | 3.47.7 | Comes with Dart 3.13.5. `pubspec.yaml` needs Dart `^3.13.2`. |
| bonfire | 4.0.0 | Locked in `pubspec.lock`. Do not upgrade it. |
| flame | 1.38.2 | Comes with bonfire. |
| Python 3 | any recent | Only for the two scripts in `tool/`. Standard library only. |

You also need the usual Flutter toolchain for each platform you build for:
Visual Studio with "Desktop development with C++" for Windows, and Android
Studio with an emulator or device for Android. Run `flutter doctor` to see
what is missing.

## Run the game

All Flutter commands run from the `dungeon_crawlers/` folder.

```bash
cd dungeon_crawlers
flutter pub get
flutter run -d windows      # or: -d chrome, -d <android device id>
```

In VS Code, the repo's `.vscode/launch.json` has three launch settings: debug,
profile and release. Each runs from `dungeon_crawlers/`.

## Build

```bash
flutter build windows       # build/windows/x64/runner/Release/
flutter build apk           # build/app/outputs/flutter-apk/app-release.apk
```

## Run the checks

Run all three before you commit.

```bash
flutter analyze             # must say "No issues found"
flutter test                # about 2.5 to 3 minutes; all 887 must pass
dart format --output=none --set-exit-if-changed lib test
```

When the packages are already fetched, add `--no-pub` to `analyze` and `test`
to skip the package check. [Testing](testing.md) explains how the suite is
laid out.

## Engine source

Look up Bonfire and Flame behaviour in the source of the locked versions.
Don't go by memory or by docs for other versions. The two engines changed a
lot between major versions. Flutter keeps the source in the pub cache, at
`<pub-cache>/hosted/pub.dev/bonfire-4.0.0/` and `.../flame-1.38.2/`. Run
`flutter pub cache list` or look at `PUB_CACHE` to find the pub cache.

## Tools

Both scripts run from `dungeon_crawlers/` and use only the Python standard
library.

| Script | What it does |
| --- | --- |
| `python tool/generate_molten_depths.py [--preview out.png]` | Rebuilds `assets/images/molten_depths/spritesheet.png` and `map.json` from the `LAYOUT` text map in the script. To change The Molten Depths, edit `LAYOUT` and run it again. |
| `python tool/gen_sfx.py assets/audio` | Rebuilds every sound effect as a WAV file. The output is the same every time, so regenerating does not create git changes. |

The Night Vault map (`assets/images/night_vault/map.json`) has no script. It
is a SpriteFusion map, so edit it in SpriteFusion. The Molten Depths script
reads it to learn which wall tile goes where.

## Files to leave alone

Flutter rewrites five generated plugin files with different line endings
after most commands, so git shows them as changed:

- `linux/flutter/generated_plugin_registrant.cc`
- `linux/flutter/generated_plugins.cmake`
- `macos/Flutter/GeneratedPluginRegistrant.swift`
- `windows/flutter/generated_plugin_registrant.cc`
- `windows/flutter/generated_plugins.cmake`

Their content does not change. Don't commit them. See
[Known issues](known-issues.md) for a fix.
