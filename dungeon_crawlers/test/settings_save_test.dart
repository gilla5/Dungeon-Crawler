import 'dart:convert';

import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/game_settings_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every field of [settings], in the order they are declared: the settings
/// have no equality of their own.
List<Object> _fields(GameSettings settings) {
  return [
    settings.masterVolume,
    settings.sfxVolume,
    settings.brightness,
    settings.joystickSensitivity,
    settings.cameraZoom,
    settings.showVirtualJoystick,
    settings.showHints,
    settings.showFps,
    settings.visualPreset,
  ];
}

/// Settings with no field at its default, so that a field that is not
/// saved, or is read back from the wrong place, shows.
const _changed = GameSettings(
  masterVolume: 0.25,
  sfxVolume: 0.5,
  brightness: 0.35,
  joystickSensitivity: 1.5,
  cameraZoom: 1.3,
  showVirtualJoystick: false,
  showHints: false,
  showFps: true,
  visualPreset: 'Sepia Vintage',
);

/// What is read from [_changed] as saved, with [changes] made to it.
GameSettings? _read(Map<String, Object?> changes) {
  final json = jsonDecode(SettingsSave.encode(_changed)) as Map;
  return SettingsSave.decode(jsonEncode({...json, ...changes}));
}

/// What is read from [_changed] as saved, with the field [key] taken out.
GameSettings? _without(String key) {
  final json = jsonDecode(SettingsSave.encode(_changed)) as Map;
  return SettingsSave.decode(jsonEncode(json..remove(key)));
}

void main() {
  const defaults = GameSettings();

  group('settings that are written', () {
    test('read back as they were, every field of them', () {
      final read = SettingsSave.decode(SettingsSave.encode(_changed));

      expect(_fields(read!), _fields(_changed));
      // The test's settings do differ from the defaults in every field.
      for (var i = 0; i < _fields(_changed).length; i++) {
        expect(_fields(_changed)[i], isNot(_fields(defaults)[i]));
      }
    });

    test('read back as they were when they are the defaults', () {
      final read = SettingsSave.decode(SettingsSave.encode(defaults));

      expect(_fields(read!), _fields(defaults));
    });

    test('read back with each look there is', () {
      for (final look in SettingsSave.visualPresets.values) {
        final read = SettingsSave.decode(
          SettingsSave.encode(GameSettings(visualPreset: look)),
        );
        expect(read!.visualPreset, look);
      }
    });

    test('are one JSON object holding the version and every field', () {
      expect(jsonDecode(SettingsSave.encode(_changed)), {
        'version': 1,
        'masterVolume': 0.25,
        'sfxVolume': 0.5,
        'brightness': 0.35,
        'joystickSensitivity': 1.5,
        'cameraZoom': 1.3,
        'showVirtualJoystick': false,
        'showHints': false,
        'showFps': true,
        // The look by its id, not by the name the dialog shows.
        'visualPreset': 'sepia_vintage',
      });
    });

    test('with a look there is not are saved with the usual one', () {
      final json = jsonDecode(
        SettingsSave.encode(const GameSettings(visualPreset: 'Neon')),
      );

      expect((json as Map)['visualPreset'], 'normal');
    });
  });

  group('there are no saved settings in', () {
    test('nothing at all', () {
      expect(SettingsSave.decode(null), isNull);
      expect(SettingsSave.decode(''), isNull);
    });

    test('text that is not JSON', () {
      expect(SettingsSave.decode('not json'), isNull);
      expect(SettingsSave.decode('{"version": 1, "bright'), isNull);
    });

    test('JSON that is not an object', () {
      for (final source in ['[]', '"Normal"', '0.5', 'true', 'null']) {
        expect(SettingsSave.decode(source), isNull, reason: source);
      }
    });

    test('an object with no version, or one that is not a number', () {
      expect(_without('version'), isNull);
      expect(_read({'version': '1'}), isNull);
      expect(_read({'version': null}), isNull);
    });

    test('settings from a newer build, or from before there were any', () {
      expect(_read({'version': 2}), isNull);
      expect(_read({'version': 0}), isNull);
    });
  });

  group('the rest is kept and one setting put right when', () {
    /// The settings were read, and every field but the one at [index] is
    /// as it was saved.
    void expectOthersKept(GameSettings? read, int index) {
      expect(read, isNotNull);
      for (var i = 0; i < _fields(_changed).length; i++) {
        if (i == index) continue;
        expect(_fields(read!)[i], _fields(_changed)[i], reason: 'field $i');
      }
    }

    test('a volume is outside 0 to 1', () {
      expect(_read({'masterVolume': -0.5})!.masterVolume, 0);
      expect(_read({'masterVolume': 1.5})!.masterVolume, 1);
      expect(_read({'masterVolume': 100})!.masterVolume, 1);
      expect(_read({'sfxVolume': -1})!.sfxVolume, 0);
      expect(_read({'sfxVolume': 7})!.sfxVolume, 1);
      expectOthersKept(_read({'masterVolume': 100}), 0);
      expectOthersKept(_read({'sfxVolume': 7}), 1);
    });

    test('the brightness is outside what its slider allows: never a screen '
        'too dark to find the slider on', () {
      expect(_read({'brightness': 0})!.brightness, 0.1);
      expect(_read({'brightness': -3})!.brightness, 0.1);
      expect(_read({'brightness': 1.01})!.brightness, 1);
      expectOthersKept(_read({'brightness': 0}), 2);
    });

    test('the joystick sensitivity is outside what its slider allows', () {
      expect(_read({'joystickSensitivity': 0})!.joystickSensitivity, 0.5);
      expect(_read({'joystickSensitivity': 50})!.joystickSensitivity, 2);
      expectOthersKept(_read({'joystickSensitivity': 50}), 3);
    });

    test('the camera zoom is outside what its slider allows', () {
      expect(_read({'cameraZoom': 0})!.cameraZoom, 0.8);
      expect(_read({'cameraZoom': 0.79})!.cameraZoom, 0.8);
      expect(_read({'cameraZoom': 1000})!.cameraZoom, 1.5);
      expectOthersKept(_read({'cameraZoom': 1000}), 4);
    });

    test('a number is at the very end of what is allowed: it is kept', () {
      expect(_read({'masterVolume': 0})!.masterVolume, 0);
      expect(_read({'sfxVolume': 1})!.sfxVolume, 1);
      expect(_read({'brightness': 0.1})!.brightness, 0.1);
      expect(_read({'joystickSensitivity': 2})!.joystickSensitivity, 2);
      expect(_read({'cameraZoom': 0.8})!.cameraZoom, 0.8);
    });

    test('a number is missing or not a number: it is its default', () {
      const numbers = [
        'masterVolume',
        'sfxVolume',
        'brightness',
        'joystickSensitivity',
        'cameraZoom',
      ];
      for (var i = 0; i < numbers.length; i++) {
        for (final read in [
          _without(numbers[i]),
          _read({numbers[i]: 'loud'}),
          _read({numbers[i]: null}),
          _read({numbers[i]: true}),
          _read({
            numbers[i]: [0.5],
          }),
        ]) {
          expect(_fields(read!)[i], _fields(defaults)[i], reason: numbers[i]);
          expectOthersKept(read, i);
        }
      }
    });

    test('a number is too large to be one', () {
      final read = SettingsSave.decode(
        '{"version": 1, "masterVolume": 1e999, "cameraZoom": -1e999}',
      );

      expect(read!.masterVolume, 1);
      expect(read.cameraZoom, 0.8);
    });

    test('a switch is missing or not true or false: it is its default', () {
      const switches = ['showVirtualJoystick', 'showHints', 'showFps'];
      for (var i = 0; i < switches.length; i++) {
        for (final read in [
          _without(switches[i]),
          _read({switches[i]: 'yes'}),
          _read({switches[i]: 1}),
          _read({switches[i]: null}),
        ]) {
          expect(
            _fields(read!)[5 + i],
            _fields(defaults)[5 + i],
            reason: switches[i],
          );
          expectOthersKept(read, 5 + i);
        }
      }
    });

    test('the look is missing, unknown or not text: it is the usual one', () {
      for (final read in [
        _without('visualPreset'),
        _read({'visualPreset': 'neon'}),
        // The name the dialog shows is not the id.
        _read({'visualPreset': 'Sepia Vintage'}),
        _read({'visualPreset': 3}),
        _read({'visualPreset': null}),
      ]) {
        expect(read!.visualPreset, 'Normal');
        expectOthersKept(read, 8);
      }
    });

    test('a whole number is written for a slider', () {
      final read = SettingsSave.decode(
        '{"version": 1, "masterVolume": 1, "joystickSensitivity": 2}',
      );

      expect(read!.masterVolume, 1.0);
      expect(read.joystickSensitivity, 2.0);
    });

    test('there is nothing but the version: every setting is its default', () {
      expect(
        _fields(SettingsSave.decode('{"version": 1}')!),
        _fields(defaults),
      );
    });
  });

  test('reading never throws, whatever it is given', () {
    const sources = [
      '{',
      '{"version": {"is": 1}}',
      '{"version": 1, "brightness": {"is": 0.5}, "showFps": []}',
      '{"version": 1, "visualPreset": {"id": "normal"}}',
      '{"version": 1, "visualPreset": ["normal"]}',
      '\u0000',
      '[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[[',
    ];

    for (final source in sources) {
      expect(
        () => SettingsSave.decode(source),
        returnsNormally,
        reason: source,
      );
    }
  });

  test('the defaults are themselves within what the sliders allow', () {
    expect(
      _fields(SettingsSave.decode(SettingsSave.encode(defaults))!),
      _fields(defaults),
    );
    expect(SettingsSave.visualPresets.values, contains(defaults.visualPreset));
  });
}
