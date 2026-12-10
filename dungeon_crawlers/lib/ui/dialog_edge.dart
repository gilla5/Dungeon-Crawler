import 'package:flutter/material.dart';

import 'game_colors.dart';

/// The edge of the game's dark dialogs, whose background is
/// [GameColors.panel]: rounded corners and a line round them, gold unless
/// [color] says otherwise.
RoundedRectangleBorder dialogEdge({Color color = GameColors.gold}) {
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(color: color, width: 2),
  );
}
