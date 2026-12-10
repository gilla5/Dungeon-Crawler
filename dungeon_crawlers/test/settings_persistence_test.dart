import 'dart:async';

import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that counts what it is asked to write.
class _CountingStore extends MemorySaveStore {
  int writes = 0;

  @override
  Future<void> write(String key, String value) {
    writes++;
    return super.write(key, value);
  }

  @override
  Future<void> delete(String key) {
    writes++;
    return super.delete(key);
  }
}

/// A store in which everything fails.
class _BrokenStore implements SaveStore {
  @override
  Future<String?> read(String key) => throw StateError('broken');

  @override
  Future<void> write(String key, String value) => throw StateError('broken');

  @override
  Future<void> delete(String key) => throw StateError('broken');
}

/// A store that never answers a read.
class _SilentStore extends MemorySaveStore {
  @override
  Future<String?> read(String key) => Completer<String?>().future;
}

/// A store that answers a read only when the test lets it, with what it
/// held when it was asked.
class _LateStore extends _CountingStore {
  final Completer<void> _answer = Completer<void>();

  /// Lets the store answer, and what follows from its answer happen.
  Future<void> answer() async {
    _answer.complete();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Future<String?> read(String key) async {
    final held = data[key];
    await _answer.future;
    return held;
  }
}

void main() {
  final controller = GameSettingsController.instance;
  late _CountingStore store;

  setUp(() {
    store = _CountingStore();
    gameSaves = GameSaves(store);
  });
  tearDown(() {
    controller.resetToDefaults();
    gameSaves = GameSaves(MemorySaveStore());
  });

  /// The settings as the store holds them now, or null if it holds none.
  GameSettings? stored() {
    return SettingsSave.decode(store.data[GameSaves.settingsKey]);
  }

  /// What the app has for settings when it is next started on [store]:
  /// nothing remembered, only what is stored.
  Future<GameSettings> afterRestart([SaveStore? from]) async {
    gameSaves = GameSaves(from ?? store);
    final restarted = GameSettingsController.fresh();
    await restarted.load();
    return restarted.value;
  }

  group('the settings controller', () {
    test('writes a changed setting, and the app has it when next started', () async {
      controller.update(
        controller.value.copyWith(
          brightness: 0.9,
          cameraZoom: 1.3,
          showFps: true,
          visualPreset: 'Moody Dark',
        ),
      );
      await gameSaves.flush();

      final restarted = await afterRestart();

      expect(restarted.brightness, 0.9);
      expect(restarted.cameraZoom, 1.3);
      expect(restarted.showFps, isTrue);
      expect(restarted.visualPreset, 'Moody Dark');
      // What was not changed is as it was.
      expect(restarted.masterVolume, 0.8);
      expect(restarted.showHints, isTrue);
    });

    test('writes RESET TO DEFAULTS, so the app starts with the defaults and '
        'not with what was set before', () async {
      controller.update(const GameSettings(brightness: 0.2, showHints: false));
      await gameSaves.flush();
      expect(stored()!.brightness, 0.2);

      controller.resetToDefaults();
      await gameSaves.flush();

      expect(stored(), isNotNull, reason: 'the defaults are written down');
      expect(stored()!.brightness, 0.6);
      expect(stored()!.showHints, isTrue);
      final restarted = await afterRestart();
      expect(restarted.brightness, 0.6);
      expect(restarted.showHints, isTrue);
    });

    test('writes once for a setting changed many times in one go, and it is '
        'the last value that is written', () async {
      // As a slider would, were one wired straight to the controller.
      for (var i = 0; i <= 20; i++) {
        controller.update(controller.value.copyWith(masterVolume: i / 20));
      }
      await gameSaves.flush();

      expect(store.writes, 1);
      expect(stored()!.masterVolume, 1.0);
    });

    test('starts with the defaults when nothing was ever saved', () async {
      final restarted = await afterRestart(MemorySaveStore());

      expect(restarted.brightness, 0.6);
      expect(restarted.visualPreset, 'Normal');
    });

    test('starts with the defaults when what was saved cannot be read', () async {
      final restarted = await afterRestart(
        MemorySaveStore({GameSaves.settingsKey: '{"version": 1, "bright'}),
      );

      expect(restarted.brightness, 0.6);
      expect(restarted.showVirtualJoystick, isTrue);
    });

    test('starts with a damaged setting put right and the rest as saved', () async {
      final restarted = await afterRestart(
        MemorySaveStore({
          GameSaves.settingsKey:
              '{"version": 1, "brightness": 0, "cameraZoom": 99, '
              '"visualPreset": "neon", "showHints": false}',
        }),
      );

      expect(restarted.brightness, 0.1);
      expect(restarted.cameraZoom, 1.5);
      expect(restarted.visualPreset, 'Normal');
      expect(restarted.showHints, isFalse);
    });

    test('does not write when it loads: what it found is what is stored', () async {
      controller.update(const GameSettings(brightness: 0.9));
      await gameSaves.flush();
      final before = store.writes;

      await afterRestart();
      await gameSaves.flush();

      expect(store.writes, before);
    });

    test('tells its listeners what it loaded', () async {
      controller.update(const GameSettings(showFps: true));
      await gameSaves.flush();
      gameSaves = GameSaves(store);
      final restarted = GameSettingsController.fresh();
      var told = 0;
      restarted.addListener(() => told++);

      await restarted.load();

      expect(told, 1);
      expect(restarted.value.showFps, isTrue);
    });

    test('loads and changes settings with a store in which everything '
        'fails', () async {
      gameSaves = GameSaves(_BrokenStore());
      final restarted = GameSettingsController.fresh();

      await expectLater(restarted.load(), completes);
      expect(restarted.value.brightness, 0.6);
      expect(
        () => restarted.update(const GameSettings(brightness: 0.3)),
        returnsNormally,
      );
      expect(restarted.resetToDefaults, returnsNormally);
      await gameSaves.flush();
    });

    test('does not wait on a store that never answers', () async {
      gameSaves = GameSaves(
        _SilentStore(),
        readTimeout: const Duration(milliseconds: 30),
      );
      final restarted = GameSettingsController.fresh();

      final watch = Stopwatch()..start();
      await restarted.load();

      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(restarted.value.brightness, 0.6);
    });

    group('started on a store too slow to wait for', () {
      const saved = GameSettings(
        brightness: 0.9,
        cameraZoom: 1.3,
        visualPreset: 'Moody Dark',
        showHints: false,
      );
      late _LateStore slow;
      late GameSettingsController restarted;

      /// Starts the app on a store that holds [saved] and has not said so
      /// by the time the wait for it is over.
      setUp(() async {
        slow = _LateStore();
        slow.data[GameSaves.settingsKey] = SettingsSave.encode(saved);
        gameSaves = GameSaves(
          slow,
          readTimeout: const Duration(milliseconds: 30),
        );
        restarted = GameSettingsController.fresh();
        await restarted.load();
      });

      test('starts with the defaults, and has the saved settings as soon as '
          'the store gives them', () async {
        expect(restarted.value.brightness, 0.6);
        var told = 0;
        restarted.addListener(() => told++);

        await slow.answer();

        expect(restarted.value.brightness, 0.9);
        expect(restarted.value.cameraZoom, 1.3);
        expect(restarted.value.visualPreset, 'Moody Dark');
        expect(restarted.value.showHints, isFalse);
        expect(told, 1);
        await gameSaves.flush();
        expect(slow.writes, 0, reason: 'what it found is what is stored');
      });

      test('does not lose them to the first setting changed afterwards', () async {
        await slow.answer();

        // As SAVE & CLOSE does: what the dialog showed, with one change.
        restarted.update(restarted.value.copyWith(showFps: true));
        await gameSaves.flush();

        final stored = SettingsSave.decode(slow.data[GameSaves.settingsKey])!;
        expect(stored.showFps, isTrue);
        expect(stored.brightness, 0.9);
        expect(stored.cameraZoom, 1.3);
        expect(stored.visualPreset, 'Moody Dark');
        expect(stored.showHints, isFalse);
      });

      test('keeps a setting changed before the store answered: that is the '
          'newer', () async {
        restarted.update(const GameSettings(brightness: 0.3));
        await gameSaves.flush();

        await slow.answer();

        expect(restarted.value.brightness, 0.3);
        expect(restarted.value.cameraZoom, 1.0);
        final stored = SettingsSave.decode(slow.data[GameSaves.settingsKey])!;
        expect(stored.brightness, 0.3);
      });

      test('keeps the defaults it was reset to before the store answered', () async {
        restarted.resetToDefaults();

        await slow.answer();

        expect(restarted.value.brightness, 0.6);
        expect(restarted.value.showHints, isTrue);
      });
    });

    test('by default gives up on the store soon enough to start the game', () {
      expect(
        GameSaves(MemorySaveStore()).readTimeout,
        lessThanOrEqualTo(const Duration(seconds: 3)),
      );
    });
  });

  group('the settings dialog', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const SettingsDialog(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('writes what was chosen on SAVE & CLOSE', (tester) async {
      await openDialog(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      expect(store.writes, 0, reason: 'nothing is saved until it is asked');

      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pumpAndSettle();

      expect(store.writes, 1);
      expect(stored()!.showVirtualJoystick, isFalse);
      expect((await afterRestart()).showVirtualJoystick, isFalse);
    });

    testWidgets('writes the last place a slider was dragged to, once', (
      tester,
    ) async {
      await openDialog(tester);

      // All the way to the right, in several moves of the finger.
      final slider = tester.getCenter(find.byType(Slider));
      final drag = await tester.startGesture(slider);
      for (var i = 0; i < 8; i++) {
        await drag.moveBy(const Offset(40, 0));
        await tester.pump();
      }
      await drag.up();
      await tester.pump();
      expect(store.writes, 0);

      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pumpAndSettle();

      expect(store.writes, 1);
      expect(
        stored()!.joystickSensitivity,
        SettingsSave.maxJoystickSensitivity,
      );
    });

    testWidgets('writes nothing when it is closed without saving', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(store.writes, 0);
      expect(stored(), isNull);
    });

    testWidgets('writes the defaults on RESET then SAVE & CLOSE', (
      tester,
    ) async {
      controller.update(
        const GameSettings(brightness: 0.9, showVirtualJoystick: false),
      );
      await tester.pump();
      expect(stored()!.brightness, 0.9);
      await openDialog(tester);

      await tester.tap(find.text('RESET'));
      await tester.pump();
      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pumpAndSettle();

      expect(stored()!.brightness, 0.6);
      expect(stored()!.showVirtualJoystick, isTrue);
      final restarted = await afterRestart();
      expect(restarted.brightness, 0.6);
      expect(restarted.showVirtualJoystick, isTrue);
    });

    testWidgets('saves and closes with a store in which everything fails', (
      tester,
    ) async {
      gameSaves = GameSaves(_BrokenStore());
      await openDialog(tester);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsDialog), findsNothing);
      expect(controller.value.showVirtualJoystick, isFalse);
    });

    testWidgets('allows exactly what a save is held to: a saved setting is '
        'never one the dialog could not have made', (tester) async {
      await openDialog(tester);

      /// The least and the most of each slider on the tab called [tab].
      Future<List<(double, double)>> slidersOf(String tab) async {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        return [
          for (final slider in tester.widgetList<Slider>(find.byType(Slider)))
            (slider.min, slider.max),
        ];
      }

      expect(await slidersOf('CONTROLS'), [
        (
          SettingsSave.minJoystickSensitivity,
          SettingsSave.maxJoystickSensitivity,
        ),
      ]);
      expect(await slidersOf('DISPLAY'), [
        (SettingsSave.minBrightness, SettingsSave.maxBrightness),
        (SettingsSave.minCameraZoom, SettingsSave.maxCameraZoom),
      ]);
      // Still on DISPLAY: the looks on offer are the looks a save may name.
      expect(
        [
          for (final chip in tester.widgetList<ChoiceChip>(
            find.byType(ChoiceChip),
          ))
            (chip.label as Text).data,
        ],
        SettingsSave.visualPresets.values,
      );
      expect(await slidersOf('AUDIO'), [
        (SettingsSave.minVolume, SettingsSave.maxVolume),
        (SettingsSave.minVolume, SettingsSave.maxVolume),
      ]);
    });

    testWidgets('moves each slider in steps: a tenth for sensitivity and '
        'zoom, a twentieth for brightness and the volumes', (tester) async {
      await openDialog(tester);

      Future<List<int?>> stepsOf(String tab) async {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        return [
          for (final slider in tester.widgetList<Slider>(find.byType(Slider)))
            slider.divisions,
        ];
      }

      expect(await stepsOf('CONTROLS'), [15]);
      expect(await stepsOf('DISPLAY'), [18, 7]);
      expect(await stepsOf('AUDIO'), [20, 20]);
    });
  });
}
