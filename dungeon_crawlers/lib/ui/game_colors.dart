import 'package:flutter/painting.dart';

/// The colours of the menus, dialogs and HUD.
abstract final class GameColors {
  /// Parchment gold: titles, borders, icons and the XP bar.
  static const gold = Color(0xFFE7D2A4);

  /// Rust red: the main button of a dialog or screen, and what is selected.
  static const ember = Color(0xFF8F351F);

  /// Near black brown: the background of every dialog.
  static const panel = Color(0xFF1C1510);

  /// Dark wood brown: the app's seed colour, and tiles and tracks behind
  /// what is not selected.
  static const wood = Color(0xFF3D2C1E);
}
