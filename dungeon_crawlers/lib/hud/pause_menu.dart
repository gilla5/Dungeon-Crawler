import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/game_colors.dart';

/// The menu shown while the player has paused the game: carry on, change
/// the settings, or leave for the main menu.
///
/// It only shows the choices. The page that opens it pauses the game for
/// as long as it is up and decides what each choice does. [onSettings] and
/// [onQuit] open what they open over this menu, which is still here when
/// they close.
///
/// A touch outside it does not close it: a game that had paused itself
/// because the phone went into a pocket would start again at the first
/// thing to brush the screen. The system back button does, and so does
/// Escape, which on a keyboard is what opened it.
class PauseMenu extends StatelessWidget {
  const PauseMenu({
    required this.onResume,
    required this.onSettings,
    required this.onQuit,
    super.key,
  });

  final VoidCallback onResume;
  final VoidCallback onSettings;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onResume},
      // Something inside has to hold the focus for the shortcut to be
      // heard, and the buttons take it only once Tab is pressed.
      child: Focus(
        autofocus: true,
        child: AlertDialog(
          backgroundColor: GameColors.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: GameColors.gold, width: 2),
          ),
          title: const Text(
            'PAUSED',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: GameColors.gold,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 4,
            ),
          ),
          // Scrolls if it must: a phone on its side is 360 high, and the
          // title and three buttons come to about 290.
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameColors.ember,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(200, 48),
                  ),
                  onPressed: onResume,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('RESUME'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: GameColors.gold,
                    side: const BorderSide(color: GameColors.gold),
                    minimumSize: const Size(200, 48),
                  ),
                  onPressed: onSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('SETTINGS'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white38),
                    minimumSize: const Size(200, 48),
                  ),
                  onPressed: onQuit,
                  icon: const Icon(Icons.exit_to_app_outlined),
                  label: const Text('QUIT TO MENU'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hears Escape for the page. Given to the game's keyboard as one more
/// listener, beside the hero.
///
/// It has to listen there. While the game has the focus, its keyboard
/// answers for every key, Escape among them, so that the arrow keys do not
/// walk the focus off onto the buttons of the HUD; and a key that has been
/// answered for is never offered to the widgets around the game.
class PauseKeyListener with PlayerControllerListener {
  PauseKeyListener(this.onPause);

  final VoidCallback onPause;

  @override
  void onJoystickAction(JoystickActionEvent event) {
    if (event.event == ActionEvent.DOWN &&
        event.id == LogicalKeyboardKey.escape) {
      onPause();
    }
  }
}
