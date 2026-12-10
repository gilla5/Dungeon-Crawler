import 'package:flutter/widgets.dart';

import 'game_audio.dart';

/// Silences the game while the app is in the background, and lets it sound
/// again when the app is back. Nothing does this for a Flutter app: left
/// alone, the dungeon's ambience would go on playing from a pocket.
///
/// It goes round the whole app, once, and not round the game page: sound
/// is the app's, and whatever is still playing as the player leaves a
/// dungeon is silenced as well.
class SoundLifecycle extends StatefulWidget {
  const SoundLifecycle({required this.child, super.key});

  final Widget child;

  @override
  State<SoundLifecycle> createState() => _SoundLifecycleState();
}

class _SoundLifecycleState extends State<SoundLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        gameSounds.suspend();
      case AppLifecycleState.resumed:
        gameSounds.resume();
      case AppLifecycleState.inactive:
        // On screen but not in front, as under the notification shade or
        // beside another app. It is passed through on the way out and on
        // the way back as well, and changes nothing either way: what was
        // sounding goes on, and what was silenced waits for `resumed`.
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
