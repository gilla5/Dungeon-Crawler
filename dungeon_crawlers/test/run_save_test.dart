import 'dart:convert';

import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:flutter_test/flutter_test.dart';

/// A game of two heroes, two weapons and two dungeons, where a level takes
/// 50 XP for each level reached and level 8 is the highest: the real
/// game's rules in small, so that this test needs none of its code.
const _catalog = SaveCatalog(
  heroIds: {'knight', 'orc'},
  weaponIds: {'blade', 'axe'},
  dungeonCount: 2,
  maxLevel: 8,
  xpToNext: _xpToNext,
);

int _xpToNext(int level) => level >= 8 ? 0 : 50 * level;

/// A save in good order, as a map to damage one field of.
Map<String, Object?> _good() {
  return {
    'version': 1,
    'hero': 'orc',
    'dungeon': 1,
    'potions': 2,
    'weapons': ['blade'],
    'equipped': 'blade',
    'level': 3,
    'xp': 40,
  };
}

/// What is read from [_good] with [changes] made to it. A change to null
/// writes a JSON null; see [_without] for a field that is not there.
RunSave? _read(Map<String, Object?> changes) {
  return RunSave.decode(jsonEncode({..._good(), ...changes}), _catalog);
}

/// What is read from [_good] with the field [key] taken out.
RunSave? _without(String key) {
  return RunSave.decode(jsonEncode(_good()..remove(key)), _catalog);
}

void main() {
  const whole = RunSave(
    heroId: 'orc',
    dungeonIndex: 1,
    potions: 2,
    weaponIds: ['blade'],
    equippedWeaponId: 'blade',
    level: 3,
    xp: 40,
  );

  group('a save that is written', () {
    test('reads back as it was', () {
      expect(RunSave.decode(whole.encode(), _catalog), whole);
    });

    test('reads back as it was for a new run, which carries nothing', () {
      const fresh = RunSave(heroId: 'knight', dungeonIndex: 0);

      final read = RunSave.decode(fresh.encode(), _catalog);

      expect(read, fresh);
      expect(read!.potions, 0);
      expect(read.weaponIds, isEmpty);
      expect(read.equippedWeaponId, isNull);
      expect(read.level, 1);
      expect(read.xp, 0);
    });

    test('reads back with every weapon, in order, and none equipped', () {
      const armed = RunSave(
        heroId: 'knight',
        dungeonIndex: 1,
        weaponIds: ['axe', 'blade'],
      );

      expect(RunSave.decode(armed.encode(), _catalog), armed);
    });

    test('is one JSON object holding the version and ids, not names', () {
      expect(jsonDecode(whole.encode()), {
        'version': 1,
        'hero': 'orc',
        'dungeon': 1,
        'potions': 2,
        'weapons': ['blade'],
        'equipped': 'blade',
        'level': 3,
        'xp': 40,
      });
    });

    test('the good save these tests damage is itself good', () {
      expect(_read({}), whole);
    });
  });

  group('there is no save in', () {
    test('nothing at all', () {
      expect(RunSave.decode(null, _catalog), isNull);
      expect(RunSave.decode('', _catalog), isNull);
    });

    test('text that is not JSON', () {
      expect(RunSave.decode('not json', _catalog), isNull);
      expect(RunSave.decode('{"version": 1, "hero": "or', _catalog), isNull);
    });

    test('JSON that is not an object', () {
      for (final source in ['[]', '"orc"', '3', 'true', 'null', '[1, 2]']) {
        expect(RunSave.decode(source, _catalog), isNull, reason: source);
      }
    });

    test('an object with no version, or one that is not a number', () {
      expect(_without('version'), isNull);
      expect(_read({'version': '1'}), isNull);
      expect(_read({'version': null}), isNull);
      expect(_read({'version': 1.5}), isNull);
    });

    test('a save from a newer build, whose fields may mean anything', () {
      expect(_read({'version': 2}), isNull);
      expect(_read({'version': 999}), isNull);
    });

    test('a save with a version from before there were any', () {
      expect(_read({'version': 0}), isNull);
      expect(_read({'version': -1}), isNull);
    });

    test('a save with no hero, or one that is not text', () {
      expect(_without('hero'), isNull);
      expect(_read({'hero': null}), isNull);
      expect(_read({'hero': 3}), isNull);
      expect(
        _read({
          'hero': ['orc'],
        }),
        isNull,
      );
    });

    test('a save for a hero there is not', () {
      expect(_read({'hero': 'wizard'}), isNull);
      expect(_read({'hero': ''}), isNull);
      // The name on screen is not the id.
      expect(_read({'hero': 'Orc'}), isNull);
    });

    test('a save with no dungeon, or one that is not a whole number', () {
      expect(_without('dungeon'), isNull);
      expect(_read({'dungeon': null}), isNull);
      expect(_read({'dungeon': '1'}), isNull);
      expect(_read({'dungeon': 0.5}), isNull);
    });

    test('a save for a dungeon there is not', () {
      expect(_read({'dungeon': -1}), isNull);
      expect(_read({'dungeon': 2}), isNull);
      expect(_read({'dungeon': 1000000}), isNull);
    });
  });

  group('the run is kept and put right when', () {
    test('the potions are missing or not a number: there are none', () {
      expect(_without('potions')!.potions, 0);
      expect(_read({'potions': 'many'})!.potions, 0);
      expect(_read({'potions': null})!.potions, 0);
      expect(_read({'potions': 1.5})!.potions, 0);
    });

    test('the potions are fewer than none or more than can be carried', () {
      expect(_read({'potions': -3})!.potions, 0);
      expect(_read({'potions': 100})!.potions, RunSave.maxPotions);
      expect(_read({'potions': 1 << 40})!.potions, RunSave.maxPotions);
      expect(_read({'potions': 99})!.potions, 99);
    });

    test('the weapons are missing or not a list: there are none, and so '
        'none is equipped', () {
      for (final read in [
        _without('weapons'),
        _read({'weapons': 'blade'}),
        _read({'weapons': null}),
        _read({'weapons': 3}),
      ]) {
        expect(read!.weaponIds, isEmpty);
        expect(read.equippedWeaponId, isNull);
        // The rest of the run is untouched.
        expect(read.potions, 2);
        expect(read.level, 3);
      }
    });

    test('a weapon does not exist: it is dropped and the others kept', () {
      final read = _read({
        'weapons': ['bow', 'blade', 7, null, 'axe'],
      })!;

      expect(read.weaponIds, ['blade', 'axe']);
      expect(read.equippedWeaponId, 'blade');
    });

    test('a weapon is listed twice: it is carried once', () {
      expect(
        _read({
          'weapons': ['blade', 'axe', 'blade'],
        })!.weaponIds,
        ['blade', 'axe'],
      );
    });

    test('the equipped weapon is not one that is carried: none is', () {
      expect(_read({'equipped': 'axe'})!.equippedWeaponId, isNull);
      expect(_read({'equipped': 'bow'})!.equippedWeaponId, isNull);
      expect(_read({'equipped': 3})!.equippedWeaponId, isNull);
      expect(_without('equipped')!.equippedWeaponId, isNull);
      expect(
        _read({
          'weapons': ['bow'],
          'equipped': 'bow',
        })!.equippedWeaponId,
        isNull,
      );
    });

    test('the level is missing or not a number: it is 1', () {
      expect(_without('level')!.level, 1);
      expect(_read({'level': 'high'})!.level, 1);
      expect(_read({'level': null})!.level, 1);
    });

    test('the level is outside what a hero can be', () {
      expect(_read({'level': 0})!.level, 1);
      expect(_read({'level': -5})!.level, 1);
      expect(_read({'level': 9})!.level, 8);
      expect(_read({'level': 1 << 40})!.level, 8);
    });

    test('the experience is missing or not a number: there is none', () {
      expect(_without('xp')!.xp, 0);
      expect(_read({'xp': '40'})!.xp, 0);
      expect(_read({'xp': null})!.xp, 0);
    });

    test('the experience is less than none', () {
      expect(_read({'xp': -1})!.xp, 0);
    });

    test('the experience is more than the level holds: reading a save '
        'gains no level', () {
      // Level 3 takes 150.
      expect(_read({'xp': 149})!.xp, 149);
      expect(_read({'xp': 150})!.xp, 149);
      expect(_read({'xp': 1 << 40})!.xp, 149);
      expect(_read({'xp': 1 << 40})!.level, 3);
    });

    test('the experience is for a level that was put right', () {
      // No level given, so level 1, which takes 50.
      final read = RunSave.decode(
        jsonEncode(
          _good()
            ..remove('level')
            ..['xp'] = 120,
        ),
        _catalog,
      )!;
      expect(read.level, 1);
      expect(read.xp, 49);
    });

    test('there is experience at the highest level, which holds none', () {
      expect(_read({'level': 8, 'xp': 10})!.xp, 0);
      expect(_read({'level': 20, 'xp': 10})!.xp, 0);
    });

    test('a whole number is written with a decimal point', () {
      final read = _read({
        'version': 1.0,
        'dungeon': 1.0,
        'potions': 2.0,
        'level': 3.0,
        'xp': 40.0,
      });

      expect(read, whole);
    });

    test('there are fields this build does not know', () {
      expect(_read({'gold': 500, 'pet': 'bat'}), whole);
    });
  });

  test('reading never throws, whatever it is given', () {
    const sources = [
      '{',
      '}',
      '{"version": 1}',
      '{"version": 1, "hero": "orc"}',
      '{"version": 1, "hero": "orc", "dungeon": 1e999}',
      '{"version": 1, "hero": "orc", "dungeon": 0, "level": 1e999}',
      '{"version": 1, "hero": "orc", "dungeon": 0, "xp": -1e999}',
      '{"version": 1, "hero": "orc", "dungeon": 0, "weapons": [[["blade"]]]}',
      '{"version": 1, "hero": {"id": "orc"}, "dungeon": {}}',
      '{"version": {"is": 1}}',
      '\u0000\u0001\u0002',
      '[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[',
    ];

    for (final source in sources) {
      expect(
        () => RunSave.decode(source, _catalog),
        returnsNormally,
        reason: source,
      );
    }
  });

  test('a save is only ever read into something the game can play', () {
    // Every field wrong at once, short of the ones that mean no save.
    final read = RunSave.decode(
      jsonEncode({
        'version': 1,
        'hero': 'knight',
        'dungeon': 0,
        'potions': -9,
        'weapons': {'blade': true},
        'equipped': 'blade',
        'level': 400,
        'xp': -400,
      }),
      _catalog,
    );

    expect(read, const RunSave(heroId: 'knight', dungeonIndex: 0, level: 8));
  });
}
