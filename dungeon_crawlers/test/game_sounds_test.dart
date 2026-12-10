import 'package:dungeon_crawlers/audio/game_audio.dart';
import 'package:dungeon_crawlers/settings/game_settings_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/recording_audio.dart';

/// A device on which everything fails.
class _BrokenAudio implements GameAudio {
  int calls = 0;

  Never _fail() {
    calls++;
    throw StateError('broken');
  }

  @override
  Future<void> init() => _fail();

  @override
  void play(Sfx sfx, double volume) => _fail();

  @override
  void loopAmbience(double volume) => _fail();

  @override
  void stopAmbience() => _fail();

  @override
  void pauseAll() => _fail();

  @override
  void resumeAll() => _fail();
}

void main() {
  const full = GameSettings(masterVolume: 1, sfxVolume: 1);
  const page = 'a game page';

  late RecordingAudio device;
  late double now;

  /// Sounds playing through [device], at a time the test sets.
  GameSounds sounds([GameSettings settings = const GameSettings()]) {
    return GameSounds(device, settings: settings, clock: () => now);
  }

  setUp(() {
    device = RecordingAudio();
    now = 0;
  });

  group('an effect', () {
    test('plays at the master volume times the effects volume', () {
      sounds(const GameSettings(masterVolume: 0.5, sfxVolume: 0.4))
          .play(Sfx.hit);

      expect(device.played, hasLength(1));
      expect(device.played.single.sfx, Sfx.hit);
      expect(device.played.single.volume, closeTo(0.2, 1e-9));
    });

    test('plays at the default settings until told otherwise', () {
      GameSounds(device).play(Sfx.pickup);

      expect(device.played.single.volume, closeTo(0.64, 1e-9));
    });

    test('is not asked for at all when either volume is 0', () {
      sounds(const GameSettings(masterVolume: 0)).play(Sfx.hit);
      sounds(const GameSettings(sfxVolume: 0)).play(Sfx.hit);

      expect(device.played, isEmpty);
    });

    test('uses new settings from the next one on', () {
      final game = sounds(full);
      game.play(Sfx.hit);

      game.applySettings(const GameSettings(masterVolume: 0.5, sfxVolume: 1));
      now = 1;
      game.play(Sfx.hit);
      game.applySettings(const GameSettings(masterVolume: 0, sfxVolume: 1));
      now = 2;
      game.play(Sfx.hit);

      expect([for (final one in device.played) one.volume], [1, 0.5]);
    });

    test('asked for several times in one frame plays once', () {
      final game = sounds();

      // One swing, three enemies in its way.
      game.play(Sfx.hit);
      game.play(Sfx.hit);
      game.play(Sfx.hit);

      expect(device.sounds, [Sfx.hit]);
    });

    test('plays again once its gap has passed, and not before', () {
      final game = sounds();
      game.play(Sfx.hit);

      now = Sfx.hit.gap / 2;
      game.play(Sfx.hit);
      expect(device.sounds, [Sfx.hit]);

      now = Sfx.hit.gap;
      game.play(Sfx.hit);
      expect(device.sounds, [Sfx.hit, Sfx.hit]);
    });

    test('does not hold back a different effect', () {
      final game = sounds();

      game.play(Sfx.hit);
      game.play(Sfx.enemyDeath);
      game.play(Sfx.levelUp);

      expect(device.sounds, [Sfx.hit, Sfx.enemyDeath, Sfx.levelUp]);
    });

    test('silenced by the settings does not use up its gap', () {
      final game = sounds(const GameSettings(sfxVolume: 0));
      game.play(Sfx.levelUp);

      game.applySettings(full);
      game.play(Sfx.levelUp);

      expect(device.sounds, [Sfx.levelUp]);
    });
  });

  group('a preview', () {
    test('plays at the volume of the settings it is given, not of those '
        'in force', () {
      final game = sounds(full);

      game.preview(
        Sfx.hit,
        const GameSettings(masterVolume: 0.5, sfxVolume: 0.5),
      );

      expect(device.played.single.volume, 0.25);
      // And changes nothing: the next effect is at the settings in force.
      now = 1;
      game.play(Sfx.hit);
      expect(device.played.last.volume, 1);
    });

    test('of settings that silence effects plays nothing', () {
      final game = sounds(full);

      game.preview(Sfx.hit, const GameSettings(masterVolume: 0));
      game.preview(Sfx.hit, const GameSettings(sfxVolume: 0));

      expect(device.played, isEmpty);
    });

    test('is not held back by a gap: each one was asked for by hand', () {
      final game = sounds(full);

      game.preview(Sfx.hit, full);
      game.preview(Sfx.hit, full);

      expect(device.sounds, [Sfx.hit, Sfx.hit]);
    });
  });

  group('the ambience', () {
    test('is not playing until it is asked for', () {
      sounds().applySettings(full);

      expect(device.orders, isEmpty);
    });

    test('loops at its share of the master volume', () {
      sounds(const GameSettings(masterVolume: 0.8, sfxVolume: 0))
          .startAmbience(page);

      expect(device.ambience, closeTo(0.28, 1e-9));
    });

    test('changes volume at once when the settings change', () {
      final game = sounds(full)..startAmbience(page);
      expect(device.ambience, 0.35);

      game.applySettings(const GameSettings(masterVolume: 0.6));

      expect(device.ambience, closeTo(0.21, 1e-9));
      expect(device.orders, ['loop 0.35', 'loop 0.21']);
    });

    test('is stopped, not turned down to nothing, when the master volume '
        'goes to 0, and starts again when it comes back', () {
      final game = sounds(full)..startAmbience(page);

      game.applySettings(const GameSettings(masterVolume: 0));
      expect(device.ambience, isNull);
      expect(device.orders, ['loop 0.35', 'stop']);

      game.applySettings(const GameSettings(masterVolume: 1));
      expect(device.ambience, 0.35);
    });

    test('asked for with the master volume at 0 starts when it is '
        'turned up', () {
      final game = sounds(const GameSettings(masterVolume: 0))
        ..startAmbience(page);
      expect(device.orders, isEmpty);

      game.applySettings(full);

      expect(device.ambience, 0.35);
    });

    test('is told to the device once, however often it is asked for or '
        'the settings are set to the same thing', () {
      final game = sounds(full)
        ..startAmbience(page)
        ..startAmbience(page)
        ..applySettings(full)
        ..applySettings(const GameSettings(masterVolume: 1, sfxVolume: 0.1));

      expect(device.orders, ['loop 0.35']);

      game
        ..stopAmbience(page)
        ..stopAmbience(page);
      expect(device.orders, ['loop 0.35', 'stop']);
    });

    test('stops for whoever started it', () {
      final game = sounds(full)..startAmbience(page);

      game.stopAmbience(page);

      expect(device.ambience, isNull);
    });

    test('is not stopped by a page that has been replaced: the next page '
        'starts it before the last one is torn down', () {
      const next = 'the next game page';
      final game = sounds(full)
        ..startAmbience(page)
        ..startAmbience(next);

      game.stopAmbience(page);
      expect(device.ambience, 0.35);
      expect(device.orders, ['loop 0.35']);

      game.stopAmbience(next);
      expect(device.ambience, isNull);
    });
  });

  group('in the background', () {
    test('everything is silenced, and the ambience carries on when the '
        'app is back', () {
      final game = sounds(full)..startAmbience(page);

      game.suspend();
      expect(device.paused, isTrue);
      expect(device.ambienceHeard, isFalse);

      game.resume();
      expect(device.paused, isFalse);
      expect(device.ambienceHeard, isTrue);
      expect(device.orders, ['loop 0.35', 'pause', 'resume']);
    });

    test('no effect or preview is asked for', () {
      final game = sounds(full)..suspend();

      game.play(Sfx.hit);
      game.preview(Sfx.hit, full);
      expect(device.played, isEmpty);

      game.resume();
      game.play(Sfx.hit);
      expect(device.sounds, [Sfx.hit]);
    });

    test('an ambience that was not playing does not start on the way '
        'back', () {
      sounds(full)
        ..suspend()
        ..resume();

      expect(device.ambience, isNull);
      expect(device.orders, ['pause', 'resume']);
    });

    test('the ambience is left alone, and is put right on the way back', () {
      final game = sounds(full)
        ..startAmbience(page)
        ..suspend();

      // Stopped and its volume changed while nothing can be heard.
      game.applySettings(const GameSettings(masterVolume: 0.5));
      game.stopAmbience(page);
      expect(device.orders, ['loop 0.35', 'pause']);

      game.resume();
      expect(device.orders, ['loop 0.35', 'pause', 'resume', 'stop']);
      expect(device.ambienceHeard, isFalse);
    });

    test('an ambience asked for there starts on the way back', () {
      final game = sounds(full)..suspend();

      game.startAmbience(page);
      expect(device.ambience, isNull);

      game.resume();
      expect(device.ambience, 0.35);
    });

    test('going there twice, or coming back twice, is the same as once', () {
      sounds(full)
        ..suspend()
        ..suspend()
        ..resume()
        ..resume();

      expect(device.orders, ['pause', 'resume']);
    });
  });

  test('a device on which everything fails breaks nothing', () {
    final broken = _BrokenAudio();
    final game = GameSounds(broken, settings: full);

    expect(() {
      game
        ..play(Sfx.hit)
        ..preview(Sfx.hit, full)
        ..startAmbience(page)
        ..applySettings(const GameSettings(masterVolume: 0.5))
        ..suspend()
        ..resume()
        ..stopAmbience(page);
    }, returnsNormally);
    expect(broken.calls, greaterThan(4), reason: 'it was not even asked');
  });

  test('the silent device does nothing, and is what the game has until '
      'it is given another', () async {
    const silent = SilentAudio();

    await silent.init();
    silent
      ..play(Sfx.hit, 1)
      ..loopAmbience(1)
      ..stopAmbience()
      ..pauseAll()
      ..resumeAll();

    expect(gameSounds.device, isA<SilentAudio>());
  });
}
