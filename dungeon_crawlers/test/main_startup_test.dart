import 'dart:async';

import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/main.dart' as app;
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/prefs_save_store.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'support/recording_audio.dart';

/// A device's audio that is not ready until the test lets it be, as a
/// phone's is not while it loads the sounds; or that fails at it.
class _SlowAudio extends RecordingAudio {
  final Completer<void> _ready = Completer<void>();

  void ready() => _ready.complete();

  void fail() => _ready.completeError(StateError('no audio'));

  @override
  Future<void> init() async {
    await super.init();
    await _ready.future;
  }
}

/// Preferences that do not say what settings they hold until the test lets
/// them, as a device's might not while its storage is busy at start-up.
base class _SlowPreferences extends InMemorySharedPreferencesAsync {
  _SlowPreferences(super.data) : super.withData();

  final Completer<void> _answer = Completer<void>();

  void answer() => _answer.complete();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) async {
    if (key == GameSaves.settingsKey) await _answer.future;
    return super.getString(key, options);
  }
}

/// `main` is the one place that gives the game the device's preferences to
/// save to. These are the only tests that run it, and each puts the
/// plugin's in-memory fake in place of the device first: on a desktop test
/// host the plugin's real implementation writes a file.
///
/// It is the one place that gives the game the device's audio as well, and
/// each test puts a recording fake in place of that too: there is no audio
/// plugin under test, and a real player made here fails the test.
void main() {
  final real = SharedPreferencesAsyncPlatform.instance;
  final realAudio = app.createDeviceAudio;
  const options = SharedPreferencesOptions();

  /// What `main` is given for the device's audio in each test.
  late RecordingAudio audio;

  // `runApp` draws a first frame of its own, and under test that frame is
  // given the time of the last frame drawn, which belongs to the test
  // before. Each test's clock starts over, so after a test in which time
  // passed, the menu's animation would begin later than its own first tick.
  // Told that the clock has changed, the scheduler carries on from where
  // it was.
  setUp(() => SchedulerBinding.instance.resetEpoch());

  setUp(() {
    audio = RecordingAudio();
    app.createDeviceAudio = () => audio;
  });

  tearDown(() {
    SharedPreferencesAsyncPlatform.instance = real;
    gameSaves = GameSaves(MemorySaveStore());
    GameSettingsController.instance.resetToDefaults();
    app.createDeviceAudio = realAudio;
    gameSounds = GameSounds(const SilentAudio());
  });

  testWidgets('main starts the app with the settings and the run an earlier '
      'session left in the device\'s preferences', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          GameSaves.settingsKey: SettingsSave.encode(
            const GameSettings(brightness: 0.9, showFps: true),
          ),
          GameSaves.runKey: const RunSave(
            heroId: 'orc',
            dungeonIndex: 1,
            level: 3,
          ).encode(),
        });

    await app.main();

    // Before anything is drawn, the settings are the saved ones.
    expect(gameSaves.store, isA<PrefsSaveStore>());
    expect(GameSettingsController.instance.value.brightness, 0.9);
    expect(GameSettingsController.instance.value.showFps, isTrue);
    // And the game plays through the device's audio, which has been told
    // to get ready, once.
    expect(gameSounds.device, same(audio));
    expect(audio.inits, 1);
    expect(audio.played, isEmpty);
    expect(audio.orders, isEmpty, reason: 'the menus are silent');

    await tester.pump();
    expect(find.text('PLAY'), findsOneWidget);
    await tester.pump();
    await tester.pump();
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(find.text('Orc · The Molten Depths · LV 3'), findsOneWidget);
  });

  testWidgets('main starts the app with the defaults on a device that has '
      'nothing saved, and what is then changed reaches its preferences', (
    tester,
  ) async {
    final preferences = InMemorySharedPreferencesAsync.empty();
    SharedPreferencesAsyncPlatform.instance = preferences;

    await app.main();
    await tester.pump();
    await tester.pump();

    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('CONTINUE'), findsNothing);
    expect(GameSettingsController.instance.value.brightness, 0.6);

    GameSettingsController.instance.update(
      const GameSettings(cameraZoom: 1.4),
    );
    await gameSaves.flush();

    final written = await preferences.getString(GameSaves.settingsKey, options);
    expect(SettingsSave.decode(written)!.cameraZoom, 1.4);
  });

  testWidgets('main does not wait on preferences too slow to start with, '
      'and has the saved settings as soon as they come', (tester) async {
    final preferences = _SlowPreferences({
      GameSaves.settingsKey: SettingsSave.encode(
        const GameSettings(brightness: 0.9, showFps: true),
      ),
    });
    SharedPreferencesAsyncPlatform.instance = preferences;

    final starting = app.main();
    // Past the time a read is given.
    await tester.pump(const Duration(seconds: 3));
    await starting;
    await tester.pump();

    expect(find.text('PLAY'), findsOneWidget);
    expect(GameSettingsController.instance.value.brightness, 0.6);

    preferences.answer();
    await tester.pump();

    expect(GameSettingsController.instance.value.brightness, 0.9);
    expect(GameSettingsController.instance.value.showFps, isTrue);

    // And the next setting changed is written with them, not with the
    // defaults the app started on.
    GameSettingsController.instance.update(
      GameSettingsController.instance.value.copyWith(cameraZoom: 1.4),
    );
    await gameSaves.flush();

    final written = SettingsSave.decode(
      await preferences.getString(GameSaves.settingsKey, options),
    )!;
    expect(written.cameraZoom, 1.4);
    expect(written.brightness, 0.9);
    expect(written.showFps, isTrue);
  });

  testWidgets('main gives the game\'s sound the volumes an earlier session '
      'saved, and every change made to them after', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          GameSaves.settingsKey: SettingsSave.encode(
            const GameSettings(masterVolume: 0.5, sfxVolume: 0.4),
          ),
        });

    await app.main();
    await tester.pump();

    expect(gameSounds.device, same(audio));
    gameSounds.startAmbience('a game page');
    gameSounds.play(Sfx.hit);
    expect(audio.ambience, closeTo(0.5 * 0.35, 1e-9));
    expect(audio.played.single.volume, closeTo(0.2, 1e-9));

    GameSettingsController.instance.update(
      const GameSettings(masterVolume: 1, sfxVolume: 1),
    );
    expect(audio.ambience, 0.35);
    gameSounds.preview(Sfx.hit, GameSettingsController.instance.value);
    expect(audio.played.last.volume, 1);
  });

  testWidgets('main gives the game\'s sound the saved volumes when they '
      'come late, from preferences too slow to start with', (tester) async {
    final preferences = _SlowPreferences({
      GameSaves.settingsKey: SettingsSave.encode(
        const GameSettings(masterVolume: 0.5),
      ),
    });
    SharedPreferencesAsyncPlatform.instance = preferences;

    final starting = app.main();
    await tester.pump(const Duration(seconds: 3));
    await starting;
    await tester.pump();
    gameSounds.startAmbience('a game page');
    expect(audio.ambience, closeTo(0.8 * 0.35, 1e-9), reason: 'the defaults');

    preferences.answer();
    await tester.pump();

    expect(GameSettingsController.instance.value.masterVolume, 0.5);
    expect(audio.ambience, closeTo(0.5 * 0.35, 1e-9));
  });

  testWidgets('main does not wait for the audio to be ready: the app is '
      'up while it still loads, and when it fails to', (tester) async {
    final slow = _SlowAudio();
    app.createDeviceAudio = () => slow;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    await app.main();
    await tester.pump();
    await tester.pump();

    expect(find.text('PLAY'), findsOneWidget);
    expect(gameSounds.device, same(slow));
    expect(slow.inits, 1);

    slow.fail();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('PLAY'), findsOneWidget);
  });

  testWidgets('main starts the app, silent, where the device\'s audio '
      'cannot even be made', (tester) async {
    app.createDeviceAudio = () => throw StateError('no audio');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();

    await app.main();
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('PLAY'), findsOneWidget);
    expect(gameSounds.device, isA<SilentAudio>());
  });

  testWidgets('main starts the app where the plugin has nothing to talk to', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance = null;

    await app.main();
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('CONTINUE'), findsNothing);
  });
}
