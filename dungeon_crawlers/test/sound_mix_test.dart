import 'package:dungeon_crawlers/audio/sound_mix.dart';
import 'package:dungeon_crawlers/settings/game_settings_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GameSettings volumes(double master, double sfx) {
    return GameSettings(masterVolume: master, sfxVolume: sfx);
  }

  group('the volume of an effect', () {
    test('is the master volume times the effects volume', () {
      expect(SoundMix.effects(volumes(1, 1)), 1);
      expect(SoundMix.effects(volumes(0.5, 0.5)), 0.25);
      expect(SoundMix.effects(volumes(1, 0.3)), closeTo(0.3, 1e-9));
      expect(SoundMix.effects(volumes(0.3, 1)), closeTo(0.3, 1e-9));
    });

    test('is 0.64 with the settings a new player has', () {
      expect(SoundMix.effects(const GameSettings()), closeTo(0.64, 1e-9));
    });

    test('is 0 when either slider is at 0', () {
      expect(SoundMix.effects(volumes(0, 1)), 0);
      expect(SoundMix.effects(volumes(1, 0)), 0);
      expect(SoundMix.effects(volumes(0, 0)), 0);
    });

    test('is never outside 0 to 1, whatever the settings hold', () {
      expect(SoundMix.effects(volumes(5, 1)), 1);
      expect(SoundMix.effects(volumes(1, 5)), 1);
      expect(SoundMix.effects(volumes(5, 0.5)), 0.5);
      expect(SoundMix.effects(volumes(-1, 1)), 0);
      expect(SoundMix.effects(volumes(1, -1)), 0);
      // Two wrongs do not make a sound.
      expect(SoundMix.effects(volumes(-1, -1)), 0);
      expect(SoundMix.effects(volumes(double.infinity, 1)), 1);
      expect(SoundMix.effects(volumes(double.nan, 1)), 0);
      expect(SoundMix.effects(volumes(1, double.nan)), 0);
    });
  });

  group('the volume of the ambience', () {
    test('is a fixed, quiet share of the master volume', () {
      expect(SoundMix.ambienceShare, 0.35);
      expect(SoundMix.ambience(volumes(1, 1)), 0.35);
      expect(SoundMix.ambience(volumes(0.5, 1)), closeTo(0.175, 1e-9));
    });

    test('does not depend on the effects volume', () {
      expect(SoundMix.ambience(volumes(1, 0)), 0.35);
      expect(SoundMix.ambience(volumes(1, 0.2)), 0.35);
    });

    test('is 0 when the master volume is 0', () {
      expect(SoundMix.ambience(volumes(0, 1)), 0);
    });

    test('is never outside 0 to 1, whatever the settings hold', () {
      expect(SoundMix.ambience(volumes(5, 1)), 0.35);
      expect(SoundMix.ambience(volumes(-1, 1)), 0);
      expect(SoundMix.ambience(volumes(double.nan, 1)), 0);
    });

    test('is under an effect at the same settings, effects turned up', () {
      for (final master in [0.1, 0.5, 0.8, 1.0]) {
        expect(
          SoundMix.ambience(volumes(master, 1)),
          lessThan(SoundMix.effects(volumes(master, 1))),
        );
      }
    });
  });
}
