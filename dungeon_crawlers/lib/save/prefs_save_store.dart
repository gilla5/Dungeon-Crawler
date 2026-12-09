import 'package:shared_preferences/shared_preferences.dart';

import 'save_store.dart';

/// The [SaveStore] that lasts: the device's preferences, through the
/// shared_preferences plugin. This is the only file that knows the plugin,
/// and only `main` makes one of these.
///
/// Making one never throws, not even where the plugin has nothing to talk
/// to, and neither does writing or deleting: a save that cannot be written
/// is lost, and that is not worth stopping the game for. A read that fails
/// does fail, through its future. Answering null would say that nothing is
/// kept, and `GameSaves` would go on to let a new run be saved over one
/// that was there all along; told of the failure, it asks again next time.
class PrefsSaveStore implements SaveStore {
  /// Uses [prefs], or the device's own if none is given.
  PrefsSaveStore([this._prefs]);

  SharedPreferencesAsync? _prefs;

  /// The plugin, made at the first use and not in the constructor: making
  /// it throws where no implementation of the plugin is registered.
  SharedPreferencesAsync get _plugin => _prefs ??= SharedPreferencesAsync();

  @override
  Future<String?> read(String key) async {
    try {
      return await _plugin.getString(key);
    } on TypeError {
      // The plugin's way of saying that what is kept under the key is not
      // a string. That is an answer, not a failure: no save of ours is
      // there.
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _plugin.setString(key, value);
    } catch (_) {}
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _plugin.remove(key);
    } catch (_) {}
  }
}
