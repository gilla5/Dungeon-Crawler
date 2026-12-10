import 'dart:convert';

import '../settings/game_settings_model.dart';

/// How the settings are written to a save and read back. The document is
/// one JSON object holding the version and every field of [GameSettings]:
///
///     {"version": 1, "masterVolume": 0.8, "sfxVolume": 0.8,
///      "brightness": 0.6, "joystickSensitivity": 1.0, "cameraZoom": 1.0,
///      "showVirtualJoystick": true, "showHints": true, "showFps": false,
///      "visualPreset": "normal"}
///
/// Reading one never throws. A document that is missing, is not JSON or
/// not an object, or has no version or one this build does not know, is no
/// saved settings at all: the defaults stand. Otherwise each setting is
/// judged by itself, so that one bad value does not cost the player the
/// rest: a number outside what its slider allows becomes the nearest it
/// does allow, and a field that is missing, of the wrong type or names a
/// look there is not becomes its default.
abstract final class SettingsSave {
  /// The version this build writes, and the only one it reads.
  static const int version = 1;

  /// What the sliders of the settings dialog allow. A save holding anything
  /// else is damaged: a brightness of nought would be a black screen with
  /// the slider to mend it behind it.
  static const double minVolume = 0;
  static const double maxVolume = 1;
  static const double minBrightness = 0.1;
  static const double maxBrightness = 1;
  static const double minJoystickSensitivity = 0.5;
  static const double maxJoystickSensitivity = 2;
  static const double minCameraZoom = 0.8;
  static const double maxCameraZoom = 1.5;

  /// The looks the settings dialog offers, by the id each is saved under.
  /// The names are what [GameSettings.visualPreset] holds and the dialog
  /// shows, so they may be reworded; the ids may not.
  static const Map<String, String> visualPresets = {
    'normal': 'Normal',
    'moody_dark': 'Moody Dark',
    'sepia_vintage': 'Sepia Vintage',
    'high_contrast': 'High Contrast',
  };

  static const GameSettings _defaults = GameSettings();

  static String encode(GameSettings settings) {
    var preset = 'normal';
    for (final entry in visualPresets.entries) {
      if (entry.value == settings.visualPreset) preset = entry.key;
    }
    return jsonEncode({
      'version': version,
      'masterVolume': settings.masterVolume,
      'sfxVolume': settings.sfxVolume,
      'brightness': settings.brightness,
      'joystickSensitivity': settings.joystickSensitivity,
      'cameraZoom': settings.cameraZoom,
      'showVirtualJoystick': settings.showVirtualJoystick,
      'showHints': settings.showHints,
      'showFps': settings.showFps,
      'visualPreset': preset,
    });
  }

  /// The settings [source] holds, or null if it holds none: see the class
  /// for which is which.
  static GameSettings? decode(String? source) {
    if (source == null) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map || json['version'] != version) return null;
      return GameSettings(
        masterVolume: _number(
          json['masterVolume'],
          minVolume,
          maxVolume,
          _defaults.masterVolume,
        ),
        sfxVolume: _number(
          json['sfxVolume'],
          minVolume,
          maxVolume,
          _defaults.sfxVolume,
        ),
        brightness: _number(
          json['brightness'],
          minBrightness,
          maxBrightness,
          _defaults.brightness,
        ),
        joystickSensitivity: _number(
          json['joystickSensitivity'],
          minJoystickSensitivity,
          maxJoystickSensitivity,
          _defaults.joystickSensitivity,
        ),
        cameraZoom: _number(
          json['cameraZoom'],
          minCameraZoom,
          maxCameraZoom,
          _defaults.cameraZoom,
        ),
        showVirtualJoystick: _flag(
          json['showVirtualJoystick'],
          _defaults.showVirtualJoystick,
        ),
        showHints: _flag(json['showHints'], _defaults.showHints),
        showFps: _flag(json['showFps'], _defaults.showFps),
        visualPreset:
            visualPresets[json['visualPreset']] ?? _defaults.visualPreset,
      );
    } catch (_) {
      // Not JSON, or damaged in a way nothing above foresaw.
      return null;
    }
  }

  static double _number(Object? value, double min, double max, double normal) {
    if (value is! num || value.isNaN) return normal;
    return value.toDouble().clamp(min, max);
  }

  static bool _flag(Object? value, bool normal) =>
      value is bool ? value : normal;
}
