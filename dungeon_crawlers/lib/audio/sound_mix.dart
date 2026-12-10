import '../settings/game_settings_model.dart';

/// How loud things are, worked out from the two volume settings. Plain
/// arithmetic with no engine and no plugin in it.
///
/// Every volume here is from 0 to 1, and 0 means silence: whoever is given
/// a 0 plays nothing at all, and does not play something at no volume.
abstract final class SoundMix {
  /// The share of the master volume the dungeon's ambience plays at. It is
  /// a bed under the effects and must stay under them: with everything
  /// turned up it is still only a third as loud as a blow.
  static const double ambienceShare = 0.35;

  /// The volume of a sound effect: the master volume times the effects
  /// volume.
  static double effects(GameSettings settings) {
    return _unit(settings.masterVolume) * _unit(settings.sfxVolume);
  }

  /// The volume of the ambience loop. The master volume alone governs it:
  /// it is not an effect, so the effects slider leaves it be.
  static double ambience(GameSettings settings) {
    return _unit(settings.masterVolume) * ambienceShare;
  }

  /// [value] kept within 0 to 1. A save can hold anything, and a volume
  /// that is not a number at all is silence.
  static double _unit(double value) {
    if (value.isNaN) return 0;
    return value.clamp(0.0, 1.0).toDouble();
  }
}
