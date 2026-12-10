import 'package:flutter/material.dart';

/// The colour filter that the look named [preset] puts over the game. The
/// names are those of `SettingsSave.visualPresets`; a name not among them
/// is Normal, which leaves the game as it is drawn.
ColorFilter visualPresetFilter(String preset) {
  switch (preset) {
    case 'Moody Dark':
      return const ColorFilter.mode(
        Color(0x551B1B3A),
        BlendMode.darken,
      );
    case 'Sepia Vintage':
      return const ColorFilter.mode(
        Color(0x55704214),
        BlendMode.color,
      );
    case 'High Contrast':
      return const ColorFilter.mode(
        Color(0x22FFFFFF),
        BlendMode.overlay,
      );
    case 'Normal':
    default:
      return const ColorFilter.mode(
        Colors.transparent,
        BlendMode.dst,
      );
  }
}
