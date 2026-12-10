import 'package:flutter/material.dart';

import '../audio/game_audio.dart';
import '../save/game_saves.dart';
import 'game_settings_model.dart';

export 'game_settings_model.dart';

/// Global controller managing game settings state.
class GameSettingsController extends ValueNotifier<GameSettings> {
  GameSettingsController._() : super(const GameSettings()) {
    // The sound follows the settings from here, whoever changes them
    // and however they are changed: the dialog, the load at start-up, or a
    // slow store's late answer to that. It is [gameSounds] as it is at
    // each change, because `main` and the tests replace it.
    addListener(() => gameSounds.applySettings(value));
  }

  /// A controller apart from [instance], holding the defaults as a newly
  /// started app does: for testing what [load] brings back.
  @visibleForTesting
  GameSettingsController.fresh() : super(const GameSettings());

  static final GameSettingsController instance = GameSettingsController._();

  /// Every change is saved as it is made, through [gameSaves], which sees
  /// to it that a run of changes is not a run of writes.
  void update(GameSettings newSettings) {
    value = newSettings;
    gameSaves.saveSettings(newSettings);
  }

  void resetToDefaults() {
    value = const GameSettings();
    gameSaves.saveSettings(value);
  }

  /// Takes on the settings an earlier session saved, if there are any.
  /// Never throws and never takes longer than [GameSaves.readTimeout], so
  /// `main` can wait for it before showing anything. It does not write: what
  /// it found is what is stored.
  ///
  /// A store too slow to wait for is still listened to. Its settings are
  /// taken on when they come, unless some were saved in the meantime:
  /// left on the defaults, the first change made in the settings dialog
  /// would be written, defaults and all, over settings that were there all
  /// along.
  Future<void> load() async {
    final saved = await gameSaves.loadSettings(onLate: (late) => value = late);
    if (saved != null) value = saved;
  }
}
