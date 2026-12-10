/// The settings themselves, apart from the controller that holds them: plain
/// values with no Flutter in them, so that the code that saves them needs
/// none either.
library;

/// Game configuration settings model. The range each number may take, and
/// the names of the visual presets, are `SettingsSave`'s to say.
class GameSettings {
  final double masterVolume;
  final double sfxVolume;

  /// How lit the dungeon is.
  final double brightness;

  /// How fast the hero walks, as a factor of its usual speed.
  final double joystickSensitivity;
  final double cameraZoom;
  final bool showVirtualJoystick;
  final bool showHints;
  final bool showFps;
  final String visualPreset;

  const GameSettings({
    this.masterVolume = 0.8,
    this.sfxVolume = 0.8,
    this.brightness = 0.6,
    this.joystickSensitivity = 1.0,
    this.cameraZoom = 1.0,
    this.showVirtualJoystick = true,
    this.showHints = true,
    this.showFps = false,
    this.visualPreset = 'Normal',
  });

  GameSettings copyWith({
    double? masterVolume,
    double? sfxVolume,
    double? brightness,
    double? joystickSensitivity,
    double? cameraZoom,
    bool? showVirtualJoystick,
    bool? showHints,
    bool? showFps,
    String? visualPreset,
  }) {
    return GameSettings(
      masterVolume: masterVolume ?? this.masterVolume,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      brightness: brightness ?? this.brightness,
      joystickSensitivity: joystickSensitivity ?? this.joystickSensitivity,
      cameraZoom: cameraZoom ?? this.cameraZoom,
      showVirtualJoystick: showVirtualJoystick ?? this.showVirtualJoystick,
      showHints: showHints ?? this.showHints,
      showFps: showFps ?? this.showFps,
      visualPreset: visualPreset ?? this.visualPreset,
    );
  }
}
