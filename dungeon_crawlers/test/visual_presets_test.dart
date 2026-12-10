import 'package:dungeon_crawlers/save/settings_save.dart';
import 'package:dungeon_crawlers/settings/visual_presets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const normal = ColorFilter.mode(Colors.transparent, BlendMode.dst);

  test('Normal leaves the game as it is drawn', () {
    expect(visualPresetFilter('Normal'), normal);
  });

  test('every other look the settings offer has a filter of its own', () {
    final others = SettingsSave.visualPresets.values.where(
      (name) => name != 'Normal',
    );
    final filters = {for (final name in others) visualPresetFilter(name)};

    expect(others, isNotEmpty);
    expect(filters, hasLength(others.length), reason: 'two looks the same');
    expect(filters, isNot(contains(normal)), reason: 'a look left as Normal');
  });

  test('a name it does not know is Normal', () {
    expect(visualPresetFilter('Neon'), normal);
    expect(visualPresetFilter(''), normal);
  });
}
