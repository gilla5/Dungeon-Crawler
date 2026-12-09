/// Somewhere to keep a few named strings between one run of the app and the
/// next. The game saves through this and nothing else, so that only `main`
/// has to know there is a plugin, and no test ever reaches one.
abstract interface class SaveStore {
  /// What is kept under [key], or null if nothing is. Null means only
  /// that: a store that cannot be asked fails the future instead, so that
  /// what could not be read is never taken for what is not there.
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// A [SaveStore] that forgets everything when the app closes: what the game
/// has until `main` gives it a real one, and what every test saves to.
class MemorySaveStore implements SaveStore {
  MemorySaveStore([Map<String, String>? initial]) : data = {...?initial};

  /// What is kept, by key.
  final Map<String, String> data;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async {
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}
