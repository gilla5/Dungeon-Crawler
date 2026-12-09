import 'dart:async';

import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/run_checkpoint.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _dungeons = 2;

/// A run in the dungeon at [levelIndex] with [potions] potions, so that one
/// save can be told from another.
RunCheckpoint _run({int levelIndex = 0, int potions = 0}) {
  return RunCheckpoint(
    character: darkKnightCharacter,
    levelIndex: levelIndex,
    inventory: InventorySnapshot(
      potions: potions,
      weapons: const [],
      equippedWeapon: null,
    ),
    progress: const ProgressSnapshot(),
  );
}

/// A store that takes [delays] over its writes and deletes, first to last,
/// and no time over the rest. It records what was asked of it, and how many
/// writes it was ever given at once.
class _SlowStore extends MemorySaveStore {
  _SlowStore(this.delays);

  final List<Duration> delays;
  final List<String> asked = [];
  int _writes = 0;
  int _inFlight = 0;
  int mostAtOnce = 0;

  Future<void> _take(String what, void Function() apply) async {
    asked.add(what);
    final delay = _writes < delays.length ? delays[_writes] : Duration.zero;
    _writes++;
    _inFlight++;
    if (_inFlight > mostAtOnce) mostAtOnce = _inFlight;
    await Future<void>.delayed(delay);
    apply();
    _inFlight--;
  }

  @override
  Future<void> write(String key, String value) {
    return _take('write $key', () => data[key] = value);
  }

  @override
  Future<void> delete(String key) {
    return _take('delete $key', () => data.remove(key));
  }
}

/// A store that holds its first write until the test lets it go, and takes
/// no time over the rest. It records what was asked of it.
class _GatedStore extends MemorySaveStore {
  final Completer<void> _gate = Completer<void>();
  final List<String> asked = [];

  void letGo() => _gate.complete();

  @override
  Future<void> write(String key, String value) async {
    asked.add('write $key');
    if (asked.length == 1) await _gate.future;
    data[key] = value;
  }
}

/// A store that answers a read only when the test lets it, and then with
/// what it held when it was asked: by the time the answer comes, it may be
/// out of date.
class _LateStore extends MemorySaveStore {
  _LateStore(super.initial);

  final Completer<void> _answer = Completer<void>();
  int reads = 0;

  void answer() => _answer.complete();

  @override
  Future<String?> read(String key) async {
    reads++;
    final held = data[key];
    await _answer.future;
    return held;
  }
}

/// A store in which everything fails, as it is called or a moment later.
class _BrokenStore implements SaveStore {
  _BrokenStore({required this.atOnce});

  /// Whether a call throws as it is made, not through its future.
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

/// A store that never answers.
class _SilentStore implements SaveStore {
  int reads = 0;
  int writes = 0;

  @override
  Future<String?> read(String key) {
    reads++;
    return Completer<String?>().future;
  }

  @override
  Future<void> write(String key, String value) {
    writes++;
    return Completer<void>().future;
  }

  @override
  Future<void> delete(String key) {
    writes++;
    return Completer<void>().future;
  }
}

/// A store whose first read fails when the test says so, long after it was
/// asked, and whose later ones find nothing.
class _LateFailingStore extends MemorySaveStore {
  final Completer<String?> _first = Completer<String?>();
  int reads = 0;

  void fail() => _first.completeError(StateError('broken'));

  @override
  Future<String?> read(String key) {
    reads++;
    return reads == 1 ? _first.future : super.read(key);
  }
}

/// A store whose first read fails and whose later ones work.
class _FlakyStore extends MemorySaveStore {
  _FlakyStore(super.initial);

  int reads = 0;

  @override
  Future<String?> read(String key) {
    reads++;
    if (reads == 1) return Future.error(StateError('not yet'));
    return super.read(key);
  }
}

void main() {
  const quick = Duration(milliseconds: 30);

  group('the saved run', () {
    test('is not there in an empty store', () async {
      final saves = GameSaves(MemorySaveStore());

      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);
    });

    test('is in the store once saved, and a later session finds it', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);

      saves.saveRun(_run(levelIndex: 1, potions: 2));
      await saves.flush();

      expect(store.data.keys, [GameSaves.runKey]);
      // A new session: nothing remembered, only the store.
      final later = await GameSaves(store).loadRun(dungeonCount: _dungeons);
      expect(later!.levelIndex, 1);
      expect(later.inventory.potions, 2);
      expect(later.character, same(darkKnightCharacter));
    });

    test('is found the moment it is saved, before the store has it', () async {
      final store = _SlowStore([const Duration(milliseconds: 200)]);
      final saves = GameSaves(store);

      saves.saveRun(_run(potions: 4));
      final found = await saves.loadRun(dungeonCount: _dungeons);

      expect(store.data, isEmpty, reason: 'the write is still out');
      expect(found!.inventory.potions, 4);
      await saves.flush();
    });

    test('is gone from the store once cleared, and at once from here', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);
      saves.saveRun(_run());
      await saves.flush();
      expect(store.data, isNotEmpty);

      saves.clearRun();

      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);
      await saves.flush();
      expect(store.data, isEmpty);
      expect(await GameSaves(store).loadRun(dungeonCount: _dungeons), isNull);
    });

    test('is cleared from a store this session never read', () async {
      final earlier = GameSaves(MemorySaveStore());
      earlier.saveRun(_run());
      await earlier.flush();
      final saves = GameSaves(earlier.store);

      saves.clearRun();
      await saves.flush();

      expect((earlier.store as MemorySaveStore).data, isEmpty);
    });

    test('is not there if the store holds something that is no run', () async {
      for (final damaged in ['not json', '[]', '{"version": 99}', '']) {
        final saves = GameSaves(MemorySaveStore({GameSaves.runKey: damaged}));

        expect(
          await saves.loadRun(dungeonCount: _dungeons),
          isNull,
          reason: damaged,
        );
      }
    });

    test('is not there if it is for a dungeon the game does not have', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);
      saves.saveRun(_run(levelIndex: 1));
      await saves.flush();

      expect(await GameSaves(store).loadRun(dungeonCount: 1), isNull);
      expect(await GameSaves(store).loadRun(dungeonCount: 2), isNotNull);
    });

    test('can be saved over a damaged one', () async {
      final store = MemorySaveStore({GameSaves.runKey: 'not json'});
      final saves = GameSaves(store);
      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);

      saves.saveRun(_run(potions: 1));
      await saves.flush();

      final later = await GameSaves(store).loadRun(dungeonCount: _dungeons);
      expect(later!.inventory.potions, 1);
    });
  });

  group('the saved settings', () {
    test('are not there in an empty store', () async {
      expect(await GameSaves(MemorySaveStore()).loadSettings(), isNull);
    });

    test('are in the store once saved, apart from the run', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);

      saves.saveSettings(const GameSettings(brightness: 0.9, showFps: true));
      saves.saveRun(_run());
      await saves.flush();

      expect(store.data.keys, {GameSaves.settingsKey, GameSaves.runKey});
      final later = await GameSaves(store).loadSettings();
      expect(later!.brightness, 0.9);
      expect(later.showFps, isTrue);
    });

    test('are still there when the run is cleared', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);
      saves.saveSettings(const GameSettings(cameraZoom: 1.4));
      saves.saveRun(_run());
      saves.clearRun();
      await saves.flush();

      expect(store.data.keys, [GameSaves.settingsKey]);
    });

    test('are not there if the store holds something else', () async {
      final saves = GameSaves(
        MemorySaveStore({GameSaves.settingsKey: 'not json'}),
      );

      expect(await saves.loadSettings(), isNull);
    });
  });

  group('writes reach the store', () {
    test('one at a time and in order, so an older save never lands on a '
        'newer one', () async {
      // Given both at once, this store would finish the second write first
      // and be left holding the first.
      final store = _SlowStore([const Duration(milliseconds: 60), Duration.zero]);
      final saves = GameSaves(store);

      saves.saveRun(_run(levelIndex: 0));
      // Let the first write start, as a level change a moment later would.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      saves.saveRun(_run(levelIndex: 1));
      await saves.flush();

      expect(store.mostAtOnce, 1);
      expect(store.asked, hasLength(2));
      final stored = await GameSaves(store).loadRun(dungeonCount: _dungeons);
      expect(stored!.levelIndex, 1);
    });

    test('once, for a value saved many times in one go', () async {
      final store = _SlowStore([]);
      final saves = GameSaves(store);

      // As a slider dragged across its track would.
      for (var i = 0; i <= 10; i++) {
        saves.saveSettings(GameSettings(masterVolume: i / 10));
      }
      await saves.flush();

      expect(store.asked, ['write ${GameSaves.settingsKey}']);
      expect((await GameSaves(store).loadSettings())!.masterVolume, 1.0);
    });

    test('as the newest value only, for what is saved while a write is '
        'out, and never without the last', () async {
      // The first write is held open until every save below has been made,
      // so nothing here depends on how long anything takes.
      final store = _GatedStore();
      final saves = GameSaves(store);

      saves.saveSettings(const GameSettings(masterVolume: 0));
      await Future<void>.delayed(Duration.zero);
      expect(store.asked, hasLength(1), reason: 'the first write is out');
      for (var i = 1; i <= 10; i++) {
        saves.saveSettings(GameSettings(masterVolume: i / 10));
        // One at a time, as a slider's moves come, not all in one go.
        await Future<void>.delayed(Duration.zero);
      }
      expect(store.asked, hasLength(1), reason: 'the rest wait for it');
      store.letGo();
      await saves.flush();

      expect(store.asked, hasLength(2));
      expect((await GameSaves(store).loadSettings())!.masterVolume, 1.0);
    });

    test('as a delete when the run is cleared after being saved', () async {
      final store = _SlowStore([const Duration(milliseconds: 40)]);
      final saves = GameSaves(store);

      saves.saveRun(_run());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      saves.clearRun();
      await saves.flush();

      expect(store.asked, [
        'write ${GameSaves.runKey}',
        'delete ${GameSaves.runKey}',
      ]);
      expect(store.data, isEmpty);
    });

    test('as a write when a run is saved after one was cleared', () async {
      final store = _SlowStore([const Duration(milliseconds: 40)]);
      final saves = GameSaves(store);

      saves.clearRun();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      saves.saveRun(_run(potions: 7));
      await saves.flush();

      expect(store.asked.last, 'write ${GameSaves.runKey}');
      final stored = await GameSaves(store).loadRun(dungeonCount: _dungeons);
      expect(stored!.inventory.potions, 7);
    });

    test('again after the queue has emptied', () async {
      final store = MemorySaveStore();
      final saves = GameSaves(store);

      saves.saveRun(_run(potions: 1));
      await saves.flush();
      saves.saveRun(_run(potions: 2));
      await saves.flush();

      final stored = await GameSaves(store).loadRun(dungeonCount: _dungeons);
      expect(stored!.inventory.potions, 2);
    });

    test('and flush completes at once when there is nothing to write', () async {
      await expectLater(GameSaves(MemorySaveStore()).flush(), completes);
    });
  });

  group('a read', () {
    test('gives up on a store that does not answer, and finds nothing', () async {
      final store = _SilentStore();
      final saves = GameSaves(store, readTimeout: quick);

      final watch = Stopwatch()..start();
      expect(await saves.loadSettings(), isNull);
      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);

      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(store.reads, 2);
    });

    test('that fails is not taken for an empty store: the next one asks '
        'again', () async {
      final earlier = GameSaves(MemorySaveStore());
      earlier.saveRun(_run(potions: 5));
      await earlier.flush();
      final store = _FlakyStore((earlier.store as MemorySaveStore).data);
      final saves = GameSaves(store);

      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);
      final second = await saves.loadRun(dungeonCount: _dungeons);

      expect(second!.inventory.potions, 5);
    });

    test('that works is not asked of the store twice', () async {
      final store = _FlakyStore({});
      final saves = GameSaves(store);
      await saves.loadRun(dungeonCount: _dungeons);
      expect(store.reads, 1, reason: 'the one that fails');

      await saves.loadRun(dungeonCount: _dungeons);
      await saves.loadRun(dungeonCount: _dungeons);

      expect(store.reads, 2);
    });

    test('gives what was saved while a store that never answers was being '
        'asked', () async {
      final store = _SilentStore();
      final saves = GameSaves(store, readTimeout: quick, writeTimeout: quick);

      final reading = saves.loadRun(dungeonCount: _dungeons);
      saves.saveRun(_run(potions: 9));

      expect((await reading)!.inventory.potions, 9);
      await saves.flush();
    });

    test('gives what was saved while the store was being asked, which is '
        'newer than its answer', () async {
      final earlier = GameSaves(MemorySaveStore());
      earlier.saveRun(_run(potions: 1));
      await earlier.flush();
      final store = _LateStore((earlier.store as MemorySaveStore).data);
      final saves = GameSaves(store);

      final reading = saves.loadRun(dungeonCount: _dungeons);
      saves.saveRun(_run(potions: 9));
      // The store answers with the run it held when it was asked.
      store.answer();

      expect((await reading)!.inventory.potions, 9);
      final next = await saves.loadRun(dungeonCount: _dungeons);
      expect(next!.inventory.potions, 9, reason: 'the old answer was not kept');
      expect(store.reads, 1);
      await saves.flush();
    });

    test('does not bring back a run cleared while the store was being '
        'asked', () async {
      final earlier = GameSaves(MemorySaveStore());
      earlier.saveRun(_run(potions: 1));
      await earlier.flush();
      final store = _LateStore((earlier.store as MemorySaveStore).data);
      final saves = GameSaves(store);

      final reading = saves.loadRun(dungeonCount: _dungeons);
      saves.clearRun();
      store.answer();

      expect(await reading, isNull);
      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);
      await saves.flush();
      expect(store.data, isEmpty);
    });
  });

  group('an answer that comes after a read was given up on', () {
    /// A store holding [settings] and a run with five potions, which will
    /// not say so until it is let.
    Future<_LateStore> lateStore({GameSettings? settings}) async {
      final earlier = GameSaves(MemorySaveStore());
      earlier.saveRun(_run(potions: 5));
      if (settings != null) earlier.saveSettings(settings);
      await earlier.flush();
      return _LateStore((earlier.store as MemorySaveStore).data);
    }

    /// Lets [store] answer, and what follows from its answer happen.
    Future<void> answer(_LateStore store) async {
      store.answer();
      await Future<void>.delayed(Duration.zero);
    }

    test('is what the next read finds, without asking again', () async {
      final store = await lateStore();
      final saves = GameSaves(store, readTimeout: quick);
      expect(await saves.loadRun(dungeonCount: _dungeons), isNull);

      await answer(store);

      final found = await saves.loadRun(dungeonCount: _dungeons);
      expect(found!.inventory.potions, 5);
      expect(store.reads, 1);
    });

    test('is handed to whoever asked for the settings, and is not written', () async {
      final store = await lateStore(
        settings: const GameSettings(brightness: 0.9, showFps: true),
      );
      final saves = GameSaves(store, readTimeout: quick);
      final late = <GameSettings>[];

      expect(await saves.loadSettings(onLate: late.add), isNull);
      expect(late, isEmpty);
      final before = Map.of(store.data);
      await answer(store);
      await saves.flush();

      expect(late, hasLength(1));
      expect(late.single.brightness, 0.9);
      expect(late.single.showFps, isTrue);
      expect(store.data, before);
      expect((await saves.loadSettings())!.brightness, 0.9);
      expect(store.reads, 1);
    });

    test('is not handed on when it comes in time: it is what the read '
        'gives', () async {
      final store = await lateStore(settings: const GameSettings(brightness: 0.9));
      final saves = GameSaves(store);
      final late = <GameSettings>[];

      final reading = saves.loadSettings(onLate: late.add);
      await answer(store);

      expect((await reading)!.brightness, 0.9);
      expect(late, isEmpty);
    });

    test('is dropped if the settings were saved in the meantime, which is '
        'newer', () async {
      final store = await lateStore(settings: const GameSettings(brightness: 0.9));
      final saves = GameSaves(store, readTimeout: quick);
      final late = <GameSettings>[];
      await saves.loadSettings(onLate: late.add);

      saves.saveSettings(const GameSettings(brightness: 0.3));
      await answer(store);
      await saves.flush();

      expect(late, isEmpty);
      expect((await saves.loadSettings())!.brightness, 0.3);
      expect((await GameSaves(store).loadSettings())!.brightness, 0.3);
    });

    test('is not handed on when it holds no settings', () async {
      for (final held in [null, 'not json', '{"version": 99}']) {
        final store = _LateStore({GameSaves.settingsKey: ?held});
        final saves = GameSaves(store, readTimeout: quick);
        final late = <GameSettings>[];
        await saves.loadSettings(onLate: late.add);

        await answer(store);

        expect(late, isEmpty, reason: '$held');
        expect(await saves.loadSettings(), isNull, reason: '$held');
      }
    });

    test('breaks nothing when it is a failure, or when whoever asked cannot '
        'take it', () async {
      final failing = _LateFailingStore();
      final saves = GameSaves(failing, readTimeout: quick);
      expect(await saves.loadSettings(onLate: (_) {}), isNull);
      failing.fail();
      await Future<void>.delayed(Duration.zero);
      expect(await saves.loadSettings(), isNull);

      final store = await lateStore(settings: const GameSettings(brightness: 0.9));
      final others = GameSaves(store, readTimeout: quick);
      await others.loadSettings(onLate: (_) => throw StateError('cannot'));
      await answer(store);
      expect((await others.loadSettings())!.brightness, 0.9);
    });
  });

  group('a store in which everything fails', () {
    for (final atOnce in [true, false]) {
      final how = atOnce ? 'as it is called' : 'a moment later';

      test('$how breaks nothing', () async {
        final store = _BrokenStore(atOnce: atOnce);
        final saves = GameSaves(store);

        expect(await saves.loadSettings(), isNull);
        expect(await saves.loadRun(dungeonCount: _dungeons), isNull);
        expect(() => saves.saveSettings(const GameSettings()), returnsNormally);
        expect(() => saves.saveRun(_run()), returnsNormally);
        expect(saves.clearRun, returnsNormally);
        await expectLater(saves.flush(), completes);
        expect(store.calls, greaterThan(2), reason: 'it was tried');
      });

      test('$how still gives this session what it saved', () async {
        final saves = GameSaves(_BrokenStore(atOnce: atOnce));

        saves.saveRun(_run(potions: 3));
        saves.saveSettings(const GameSettings(showFps: true));
        await saves.flush();

        final run = await saves.loadRun(dungeonCount: _dungeons);
        expect(run!.inventory.potions, 3);
        expect((await saves.loadSettings())!.showFps, isTrue);
      });
    }
  });

  test('a write the store never finishes does not hold up the next', () async {
    final store = _SilentStore();
    final saves = GameSaves(store, writeTimeout: quick);

    saves.saveRun(_run());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    saves.saveSettings(const GameSettings());
    await saves.flush();

    expect(store.writes, 2);
  });

  test('the game saves in memory until it is given somewhere else', () {
    expect(gameSaves.store, isA<MemorySaveStore>());
  });
}
