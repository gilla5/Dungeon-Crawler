import 'dart:async';

import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/audio/sound_lifecycle.dart';
import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

/// A store that does not say what it holds until the test lets it.
class _SlowStore extends MemorySaveStore {
  _SlowStore(super.initial);

  final Completer<void> _answer = Completer<void>();

  void answer() => _answer.complete();

  @override
  Future<String?> read(String key) async {
    await _answer.future;
    return super.read(key);
  }
}

void main() {
  final controller = GameSettingsController.instance;
  const page = 'a game page';

  tearDown(() {
    gameSaves = GameSaves(MemorySaveStore());
    controller.resetToDefaults();
    gameSounds = GameSounds(const SilentAudio());
  });

  group('the sound follows the settings', () {
    late RecordingAudio audio;

    setUp(() {
      audio = RecordingAudio();
      gameSounds = GameSounds(audio, clock: () => 0)..startAmbience(page);
    });

    test('when they are changed', () {
      controller.update(const GameSettings(masterVolume: 0.5, sfxVolume: 0.5));

      expect(audio.ambience, closeTo(0.175, 1e-9));
      gameSounds.play(Sfx.hit);
      expect(audio.played.single.volume, 0.25);
    });

    test('when they are put back to the defaults', () {
      controller.update(const GameSettings(masterVolume: 0));
      expect(audio.ambience, isNull);

      controller.resetToDefaults();

      expect(audio.ambience, closeTo(0.28, 1e-9));
    });

    test('when an earlier session\'s are loaded as the app starts', () async {
      gameSaves = GameSaves(
        MemorySaveStore({
          GameSaves.settingsKey: SettingsSave.encode(
            const GameSettings(masterVolume: 0.5, sfxVolume: 0.2),
          ),
        }),
      );

      await controller.load();

      expect(audio.ambience, closeTo(0.175, 1e-9));
      gameSounds.play(Sfx.hit);
      expect(audio.played.single.volume, closeTo(0.1, 1e-9));
    });

    test('when a store too slow to wait for answers late', () async {
      final store = _SlowStore({
        GameSaves.settingsKey: SettingsSave.encode(
          const GameSettings(masterVolume: 0.5),
        ),
      });
      gameSaves = GameSaves(
        store,
        readTimeout: const Duration(milliseconds: 10),
      );

      await controller.load();
      expect(audio.ambience, closeTo(0.28, 1e-9), reason: 'the defaults');

      store.answer();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(controller.value.masterVolume, 0.5);
      expect(audio.ambience, closeTo(0.175, 1e-9));
    });

    test('whichever sound is the game\'s when they change', () {
      final later = RecordingAudio();
      gameSounds = GameSounds(later)..startAmbience(page);

      controller.update(const GameSettings(masterVolume: 1));

      expect(later.ambience, 0.35);
      expect(audio.ambience, closeTo(0.28, 1e-9), reason: 'left as it was');
    });
  });

  group('the AUDIO tab', () {
    late RecordingAudio audio;

    Future<void> openAudioTab(WidgetTester tester) async {
      audio = useRecordingAudio(tester);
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
      await tester.tap(find.text('AUDIO'));
      await tester.pumpAndSettle();
    }

    final sliders = find.byType(Slider);

    /// Where the slider that is [index] from the top stands, from 0 to 1.
    double valueOf(WidgetTester tester, int index) {
      return tester.widget<Slider>(sliders.at(index)).value;
    }

    /// Touches the slider that is [index] from the top [along] its length,
    /// from 0 at the left to 1 at the right, and lets go. Never on its very
    /// edge, which is not part of it.
    Future<void> setSlider(WidgetTester tester, int index, double along) async {
      final track = tester.getRect(sliders.at(index)).deflate(2);
      await tester.tapAt(
        Offset(track.left + track.width * along, track.center.dy),
      );
      await tester.pump();
    }

    testWidgets('has the two volumes, says what each governs, and promises '
        'nothing the game does not have', (tester) async {
      await openAudioTab(tester);

      expect(sliders, findsNWidgets(2));
      expect(find.text('MASTER VOLUME'), findsOneWidget);
      expect(find.text('SOUND EFFECTS (SFX)'), findsOneWidget);
      expect(
        find.text('Everything: the dungeon ambience and every sound effect'),
        findsOneWidget,
      );
      expect(
        find.text('Combat, pickup, level-up, victory and defeat sounds'),
        findsOneWidget,
      );
      expect(find.textContaining('Let go of a slider'), findsOneWidget);
      // There is no music, no footsteps and no sound for a trap of its own.
      for (final word in const ['music', 'step', 'trap', 'voice']) {
        expect(
          find.textContaining(RegExp(word, caseSensitive: false)),
          findsNothing,
          reason: word,
        );
      }
    });

    testWidgets('plays one blow as the master slider is let go, at the '
        'volume the dialog shows and not the one that is saved', (
      tester,
    ) async {
      await openAudioTab(tester);
      expect(audio.played, isEmpty, reason: 'opening it is silent');

      await setSlider(tester, 0, 0.25);

      final master = valueOf(tester, 0);
      expect(master, closeTo(0.25, 0.05));
      expect(controller.value.masterVolume, 0.8, reason: 'nothing is saved');
      expect(audio.played, hasLength(1));
      expect(audio.played.single.sfx, Sfx.hit);
      // The dialog's master volume times the effects volume, still 0.8.
      expect(audio.played.single.volume, closeTo(master * 0.8, 1e-9));
    });

    testWidgets('plays one blow as the effects slider is let go, at the '
        'dialog\'s master volume times the dialog\'s effects volume', (
      tester,
    ) async {
      await openAudioTab(tester);
      await setSlider(tester, 0, 0.5);
      await setSlider(tester, 1, 0.25);

      final master = valueOf(tester, 0);
      final effects = valueOf(tester, 1);
      expect(master, closeTo(0.5, 0.05));
      expect(effects, closeTo(0.25, 0.05));
      expect(audio.played, hasLength(2));
      expect(audio.played.last.sfx, Sfx.hit);
      expect(audio.played.last.volume, closeTo(master * effects, 1e-9));
      expect(controller.value.sfxVolume, 0.8, reason: 'nothing is saved');
    });

    testWidgets('plays once for a slider dragged a long way: when it is '
        'let go, and not at every notch on the way', (tester) async {
      await openAudioTab(tester);
      final track = tester.getRect(sliders.at(0));

      final finger = await tester.startGesture(
        track.centerRight - const Offset(2, 0),
      );
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(-track.width / 20, 0));
        await tester.pump();
      }
      expect(audio.played, isEmpty, reason: 'still held');
      await finger.up();
      await tester.pump();

      expect(valueOf(tester, 0), closeTo(0.5, 0.1));
      expect(audio.played, hasLength(1));
      expect(
        audio.played.single.volume,
        closeTo(valueOf(tester, 0) * 0.8, 1e-9),
      );
    });

    testWidgets('plays nothing for a slider let go at 0, either of them', (
      tester,
    ) async {
      await openAudioTab(tester);

      await setSlider(tester, 0, 0);
      expect(valueOf(tester, 0), 0);
      expect(audio.played, isEmpty);

      await setSlider(tester, 0, 1);
      expect(audio.played, hasLength(1));
      await setSlider(tester, 1, 0);
      expect(valueOf(tester, 1), 0);
      expect(audio.played, hasLength(1));
    });

    testWidgets('closed without saving leaves the sound as it was', (
      tester,
    ) async {
      await openAudioTab(tester);
      gameSounds.startAmbience(page);
      await setSlider(tester, 0, 0);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(controller.value.masterVolume, 0.8);
      expect(audio.ambience, closeTo(0.28, 1e-9));
      expect(audio.orders, ['loop 0.28']);
    });

    testWidgets('saved changes the ambience at once and the effects from '
        'the next one', (tester) async {
      await openAudioTab(tester);
      gameSounds.startAmbience(page);
      await setSlider(tester, 0, 1);
      await setSlider(tester, 1, 0.5);
      final effects = valueOf(tester, 1);
      audio.played.clear();

      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pumpAndSettle();

      expect(controller.value.masterVolume, 1);
      expect(controller.value.sfxVolume, effects);
      expect(audio.ambience, 0.35);
      expect(audio.played, isEmpty, reason: 'saving is silent');
      gameSounds.play(Sfx.pickup);
      expect(audio.played.single.volume, closeTo(effects, 1e-9));
    });

    testWidgets('is the only tab whose sliders make a sound', (tester) async {
      await openAudioTab(tester);

      for (final tab in const ['CONTROLS', 'DISPLAY']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        for (var i = 0; i < sliders.evaluate().length; i++) {
          await setSlider(tester, i, 0.3);
        }
      }

      expect(audio.played, isEmpty);
    });
  });

  group('round the app', () {
    testWidgets('a SoundLifecycle silences the game in the background and '
        'lets it sound again in front, whatever order the states come in', (
      tester,
    ) async {
      addTearDown(() {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      });
      final audio = useRecordingAudio(tester);
      gameSounds.startAmbience(page);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SoundLifecycle(child: Text('the app')),
        ),
      );
      expect(find.text('the app'), findsOneWidget);
      expect(audio.ambienceHeard, isTrue);

      void now(AppLifecycleState state) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }

      // Straight to paused, as a test may and a phone does not.
      now(AppLifecycleState.paused);
      expect(audio.ambienceHeard, isFalse);
      now(AppLifecycleState.resumed);
      expect(audio.ambienceHeard, isTrue);

      // Hidden and back without ever being paused.
      now(AppLifecycleState.inactive);
      expect(audio.ambienceHeard, isTrue, reason: 'still on the screen');
      now(AppLifecycleState.hidden);
      expect(audio.ambienceHeard, isFalse);
      now(AppLifecycleState.inactive);
      expect(audio.ambienceHeard, isFalse, reason: 'not in front yet');
      now(AppLifecycleState.resumed);
      expect(audio.ambienceHeard, isTrue);

      expect(audio.orders, [
        'loop 0.28',
        'pause',
        'resume',
        'pause',
        'resume',
      ]);
    });

    testWidgets('a SoundLifecycle that has gone no longer listens', (
      tester,
    ) async {
      addTearDown(() {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      });
      final audio = useRecordingAudio(tester);
      await tester.pumpWidget(const SoundLifecycle(child: SizedBox()));
      await tester.pumpWidget(const SizedBox());

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);

      expect(audio.orders, isEmpty);
    });
  });
}
