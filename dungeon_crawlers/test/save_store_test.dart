import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/prefs_save_store.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/game_settings_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Preferences that fail at everything the save store asks of them, as a
/// device with a full or damaged disk might.
base class _BrokenPreferences extends InMemorySharedPreferencesAsync {
  _BrokenPreferences() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    throw StateError('cannot read');
  }

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    throw StateError('cannot write');
  }

  @override
  Future<bool> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) {
    throw StateError('cannot delete');
  }
}

/// Preferences whose first read fails and whose later ones work, as a
/// device's might while its storage is busy.
base class _FlakyPreferences extends InMemorySharedPreferencesAsync {
  _FlakyPreferences(super.data) : super.withData();

  int reads = 0;

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    reads++;
    if (reads == 1) throw StateError('not yet');
    return super.getString(key, options);
  }
}

void main() {
  group('the store kept in memory', () {
    test('has nothing under a key until something is written to it', () async {
      final store = MemorySaveStore();

      expect(await store.read('run'), isNull);
    });

    test('gives back what was written, key by key', () async {
      final store = MemorySaveStore();

      await store.write('run', 'one');
      await store.write('settings', 'two');

      expect(await store.read('run'), 'one');
      expect(await store.read('settings'), 'two');
    });

    test('keeps only the last thing written to a key', () async {
      final store = MemorySaveStore();

      await store.write('run', 'one');
      await store.write('run', 'two');

      expect(await store.read('run'), 'two');
    });

    test(
      'has nothing under a key that was deleted, and keeps the rest',
      () async {
        final store = MemorySaveStore({'run': 'one', 'settings': 'two'});

        await store.delete('run');
        // Deleting what is not there is not an error.
        await store.delete('run');

        expect(await store.read('run'), isNull);
        expect(await store.read('settings'), 'two');
      },
    );

    test('starts with what it is given, and does not share it', () async {
      final initial = {'run': 'one'};
      final store = MemorySaveStore(initial);

      await store.write('run', 'two');

      expect(initial['run'], 'one');
      expect(store.data, {'run': 'two'});
    });
  });

  group('the store kept in the device\'s preferences', () {
    // On a desktop test host the plugin registers its real, file-backed
    // implementation. Every test here puts a fake in its place first, and
    // the real one is put back afterwards untouched.
    final real = SharedPreferencesAsyncPlatform.instance;
    late InMemorySharedPreferencesAsync preferences;

    setUp(() {
      preferences = InMemorySharedPreferencesAsync.empty();
      SharedPreferencesAsyncPlatform.instance = preferences;
    });
    tearDown(() => SharedPreferencesAsyncPlatform.instance = real);

    const options = SharedPreferencesOptions();

    test('has nothing under a key until something is written to it', () async {
      expect(await PrefsSaveStore().read('save.run'), isNull);
    });

    test(
      'writes a string under the key, where the plugin can find it',
      () async {
        final store = PrefsSaveStore();

        await store.write('save.run', '{"version": 1}');

        expect(
          await preferences.getString('save.run', options),
          '{"version": 1}',
        );
        expect(await store.read('save.run'), '{"version": 1}');
      },
    );

    test('reads what an earlier session wrote', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({'save.run': 'earlier'});

      expect(await PrefsSaveStore().read('save.run'), 'earlier');
    });

    test('keeps only the last thing written to a key', () async {
      final store = PrefsSaveStore();

      await store.write('save.run', 'one');
      await store.write('save.run', 'two');

      expect(await store.read('save.run'), 'two');
    });

    test('deletes one key and leaves the other', () async {
      final store = PrefsSaveStore();
      await store.write('save.run', 'one');
      await store.write('save.settings', 'two');

      await store.delete('save.run');

      expect(await store.read('save.run'), isNull);
      expect(await store.read('save.settings'), 'two');
    });

    test(
      'finds nothing under a key that holds something not a string',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({'save.run': 3});

        expect(await PrefsSaveStore().read('save.run'), isNull);
      },
    );

    test('swallows every failure of the plugin to write or delete, and says '
        'so when it cannot read', () async {
      SharedPreferencesAsyncPlatform.instance = _BrokenPreferences();
      final store = PrefsSaveStore();

      // Not null: that would say nothing is kept there, which is not known.
      await expectLater(store.read('save.run'), throwsStateError);
      await expectLater(store.write('save.run', 'one'), completes);
      await expectLater(store.delete('save.run'), completes);
    });

    test(
      'can be made and used where the plugin has nothing to talk to',
      () async {
        SharedPreferencesAsyncPlatform.instance = null;

        final store = PrefsSaveStore();

        // The failure comes through the future, never as the call is made.
        final reading = store.read('save.run');
        await expectLater(reading, throwsA(anything));
        await expectLater(store.write('save.run', 'one'), completes);
        await expectLater(store.delete('save.run'), completes);
      },
    );
  });

  group('the saves the game has, kept in the preferences of the device', () {
    // The two as the game has them once `main` has run. Each is tested
    // apart elsewhere; what one makes of the other's failures is tested
    // here.
    final real = SharedPreferencesAsyncPlatform.instance;
    tearDown(() => SharedPreferencesAsyncPlatform.instance = real);

    const options = SharedPreferencesOptions();
    final knight = const RunSave(
      heroId: 'dark_knight',
      dungeonIndex: 1,
      potions: 5,
    ).encode();

    test('are found by the read after one that failed: a run that could not '
        'be read is not a run that is not there', () async {
      final preferences = _FlakyPreferences({GameSaves.runKey: knight});
      SharedPreferencesAsyncPlatform.instance = preferences;
      final saves = GameSaves(PrefsSaveStore());

      expect(await saves.loadRun(dungeonCount: 2), isNull);
      final second = await saves.loadRun(dungeonCount: 2);

      expect(second, isNotNull, reason: 'the store was asked again');
      expect(second!.levelIndex, 1);
      expect(second.inventory.potions, 5);
      expect(preferences.reads, 2);
    });

    test(
      'are found once and not asked for again when the read works',
      () async {
        final preferences = _FlakyPreferences({GameSaves.runKey: knight});
        SharedPreferencesAsyncPlatform.instance = preferences;
        final saves = GameSaves(PrefsSaveStore());
        await saves.loadRun(dungeonCount: 2);

        await saves.loadRun(dungeonCount: 2);
        await saves.loadRun(dungeonCount: 2);

        expect(
          preferences.reads,
          2,
          reason: 'the one that failed and one more',
        );
      },
    );

    test('are not there, and nothing throws, when the preferences fail at '
        'everything', () async {
      SharedPreferencesAsyncPlatform.instance = _BrokenPreferences();
      final saves = GameSaves(PrefsSaveStore());

      expect(await saves.loadRun(dungeonCount: 2), isNull);
      expect(await saves.loadSettings(), isNull);
      expect(() => saves.saveSettings(const GameSettings()), returnsNormally);
      expect(saves.clearRun, returnsNormally);
      await expectLater(saves.flush(), completes);
    });

    test('are not there, and nothing throws, where the plugin has nothing to '
        'talk to', () async {
      SharedPreferencesAsyncPlatform.instance = null;
      final saves = GameSaves(PrefsSaveStore());

      expect(await saves.loadRun(dungeonCount: 2), isNull);
      expect(await saves.loadSettings(), isNull);
      expect(() => saves.saveSettings(const GameSettings()), returnsNormally);
      await expectLater(saves.flush(), completes);
    });

    test('are not there when something that is no string is kept in their '
        'place, and what is saved beside it is still written', () async {
      final preferences = InMemorySharedPreferencesAsync.withData({
        GameSaves.runKey: 3,
      });
      SharedPreferencesAsyncPlatform.instance = preferences;
      final saves = GameSaves(PrefsSaveStore());

      expect(await saves.loadRun(dungeonCount: 2), isNull);
      saves.saveSettings(const GameSettings(showFps: true));
      await saves.flush();

      final written = await preferences.getString(
        GameSaves.settingsKey,
        options,
      );
      expect(SettingsSave.decode(written)!.showFps, isTrue);
    });
  });
}
