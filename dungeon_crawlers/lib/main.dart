import 'package:flutter/material.dart';

import 'audio/audioplayers_game_audio.dart';
import 'audio/game_audio.dart';
import 'audio/sound_lifecycle.dart';
import 'menu/start_screen.dart';
import 'save/game_saves.dart';
import 'save/prefs_save_store.dart';
import 'settings/game_settings.dart';
import 'ui/game_colors.dart';

export 'game/game_page.dart' show GamePage;
export 'menu/character_gallery_screen.dart' show CharacterGalleryScreen;
export 'menu/character_selection_screen.dart'
    show CharacterSelectionScreen;
export 'menu/map_selection_screen.dart' show MapSelectionScreen;
export 'menu/start_screen.dart' show StartScreen;
export 'settings/settings_dialog.dart' show SettingsDialog;

/// Makes what `main` plays the game's sound through: the device's audio.
/// It is a variable so that the tests that run `main` can put a fake in its
/// place first. The real one cannot be made where there is no audio plugin
/// to talk to, and fails the test that tries.
GameAudio Function() createDeviceAudio = AudioplayersGameAudio.new;

/// Gives the game the device's audio. Here and nowhere else, as with the
/// saves: no test that only shows the widgets makes a sound.
///
/// Nothing waits for the device to be ready, which takes loading every
/// sound: the menus are silent anyway, and a sound asked for before then is
/// only not heard.
void _startAudio() {
  try {
    final device = createDeviceAudio();
    gameSounds = GameSounds(
      device,
      settings: GameSettingsController.instance.value,
    );
    device.init().catchError((Object _) {
      // Silence, then.
    });
  } catch (_) {
    // No sound. The game is the same without it.
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Here and nowhere else: tests show the widgets without running this, so
  // none of them reaches the device's storage.
  gameSaves = GameSaves(PrefsSaveStore());
  // Before the settings are read: they reach the sound as they arrive, now
  // or late, like every later change to them.
  _startAudio();
  try {
    // Before the first frame, so that it is drawn with the player's own
    // settings. This gives up after [GameSaves.readTimeout]: a slow or
    // broken store costs the settings, never the game.
    await GameSettingsController.instance.load();
  } catch (_) {
    // The defaults will do.
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dungeon Crawlers',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: GameColors.wood,
          brightness: Brightness.dark,
        ),
      ),
      // Round every page: no sound while the app is in the background.
      builder: (context, child) => SoundLifecycle(child: child!),
      home: const StartScreen(),
    );
  }
}
