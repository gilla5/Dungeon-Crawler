import 'dart:async';

import '../settings/game_settings_model.dart';
import 'run_checkpoint.dart';
import 'run_save.dart';
import 'save_store.dart';
import 'settings_save.dart';

/// What the game keeps between one run of the app and the next: the
/// settings and the run in progress. Everything that saves or loads goes
/// through here.
///
/// Nothing here throws, whatever the [store] does, and nothing waits on the
/// store for longer than a set time: a save that fails is lost and one
/// that cannot be read is not there, and the game goes on either way.
///
/// Writes go to the store one at a time, in the order they were asked for.
/// A store is free to finish two writes begun together in either order, and
/// the save of the dungeon before last must never land on top of the last.
/// While one write is out, later ones to the same key wait as one: only the
/// newest value is still worth writing.
class GameSaves {
  GameSaves(
    this.store, {
    this.readTimeout = const Duration(seconds: 2),
    this.writeTimeout = const Duration(seconds: 5),
  });

  /// The keys the two documents are kept under.
  static const String runKey = 'save.run';
  static const String settingsKey = 'save.settings';

  final SaveStore store;

  /// How long a read may take before it counts as having found nothing.
  /// Short: the app waits for the settings before it shows anything.
  final Duration readTimeout;

  /// How long a write may take before the next one stops waiting for it.
  final Duration writeTimeout;

  /// What each key holds as far as this session knows, null for nothing:
  /// what was last saved to it, or else what was read from it. A read is
  /// answered from here when it can be, so that what was just saved is
  /// what is found, whether or not the store has finished writing it.
  final Map<String, String?> _known = {};

  /// Writes asked for and not yet given to the store, oldest first, with
  /// null for a delete.
  final Map<String, String?> _unwritten = {};

  /// The writing in progress, or null when there is none.
  Future<void>? _writing;

  /// The saved run, or null if there is none that can be continued in a
  /// game of [dungeonCount] dungeons.
  Future<RunCheckpoint?> loadRun({required int dungeonCount}) async {
    try {
      final save = RunSave.decode(
        await _read(runKey),
        saveCatalog(dungeonCount: dungeonCount),
      );
      return save == null ? null : runCheckpointOf(save);
    } catch (_) {
      return null;
    }
  }

  /// Saves [run] in place of whatever run was saved.
  void saveRun(RunCheckpoint run) {
    try {
      _write(runKey, runSaveOf(run).encode());
    } catch (_) {
      // A run that cannot be written down is not saved. It can be played.
    }
  }

  /// Forgets the saved run: it is over.
  void clearRun() => _write(runKey, null);

  /// The saved settings, or null if there are none, or none that the store
  /// gave in time.
  ///
  /// Settings the store gives only after the read was given up on go to
  /// [onLate], unless settings were saved in the meantime. Whoever starts
  /// with the defaults for want of an answer can then take the saved ones
  /// on after all, and not write the defaults over them at the next change.
  Future<GameSettings?> loadSettings({
    void Function(GameSettings late)? onLate,
  }) async {
    try {
      return SettingsSave.decode(
        await _read(
          settingsKey,
          onLate: onLate == null
              ? null
              : (source) {
                  final late = SettingsSave.decode(source);
                  if (late != null) onLate(late);
                },
        ),
      );
    } catch (_) {
      return null;
    }
  }

  void saveSettings(GameSettings settings) {
    try {
      _write(settingsKey, SettingsSave.encode(settings));
    } catch (_) {
      // As for a run: settings that cannot be written down still apply.
    }
  }

  /// Completes when everything saved so far has been given to the store.
  Future<void> flush() => _writing ?? Future<void>.value();

  Future<String?> _read(
    String key, {
    void Function(String? late)? onLate,
  }) async {
    if (_known.containsKey(key)) return _known[key];
    String? value;
    try {
      final asked = store.read(key);
      try {
        value = await asked.timeout(readTimeout);
      } on TimeoutException {
        // Not waited for any longer, but its answer is still worth having.
        unawaited(_takeLate(key, asked, onLate));
        rethrow;
      }
    } catch (_) {
      // Broken or too slow. Not remembered as empty: the next read asks
      // again, unless a slow store has answered by then.
      return _known[key];
    }
    // Something saved while the store was being asked is newer than what
    // the store answered.
    if (_known.containsKey(key)) return _known[key];
    _known[key] = value;
    return value;
  }

  /// Waits for the answer to a read that was given up on, however long it
  /// takes. It is still what the store holds, unless something was saved
  /// in the meantime, and whoever asked is told through [onLate].
  Future<void> _takeLate(
    String key,
    Future<String?> asked,
    void Function(String? late)? onLate,
  ) async {
    try {
      final late = await asked;
      if (_known.containsKey(key)) return;
      _known[key] = late;
      onLate?.call(late);
    } catch (_) {
      // It failed after all, or whoever asked could not take the answer.
    }
  }

  void _write(String key, String? value) {
    _known[key] = value;
    _unwritten[key] = value;
    _writing ??= _writeAll();
  }

  Future<void> _writeAll() async {
    // Not before whoever asked has finished: what is saved several times
    // in one go is written once.
    await null;
    while (_unwritten.isNotEmpty) {
      final key = _unwritten.keys.first;
      final value = _unwritten.remove(key);
      try {
        final written = value == null
            ? store.delete(key)
            : store.write(key, value);
        await written.timeout(writeTimeout);
      } catch (_) {
        // Lost. This session still has it in [_known].
      }
    }
    _writing = null;
  }
}

/// The saves the game uses. They are kept in memory until `main` replaces
/// this with ones kept on the device: tests do not run `main`, so no test
/// reaches the device's storage unless it means to.
GameSaves gameSaves = GameSaves(MemorySaveStore());
