/// The hint for a player using the on-screen joystick and action buttons.
const touchControlsHint =
    'Joystick to move • Sword to attack • Shield to block • ⚙ for Settings';

/// The hint for a player on a keyboard, with the on-screen controls hidden.
const keyboardControlsHint =
    'WASD/Arrows to move • Space to Attack • Shift/F to block • '
    'Esc to pause • ⚙ for Settings';

/// The line of help at the bottom of the game screen. It names the controls
/// the player can see: a phone has no Space key to attack with.
String controlsHint({required bool touchControls}) {
  return touchControls ? touchControlsHint : keyboardControlsHint;
}
