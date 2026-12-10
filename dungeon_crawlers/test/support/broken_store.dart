import 'package:dungeon_crawlers/save/save_store.dart';

/// A store in which every read, write and delete fails, and that counts
/// them in [calls].
class BrokenStore implements SaveStore {
  BrokenStore({this.atOnce = true});

  /// Whether a call throws as it is made, rather than through its future.
  final bool atOnce;
  int calls = 0;

  Future<T> _fail<T>() {
    calls++;
    if (atOnce) throw StateError('broken');
    return Future<T>.error(StateError('broken'));
  }

  @override
  Future<String?> read(String key) => _fail();

  @override
  Future<void> write(String key, String value) => _fail();

  @override
  Future<void> delete(String key) => _fail();
}
