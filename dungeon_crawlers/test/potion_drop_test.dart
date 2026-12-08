import 'dart:math';

import 'package:dungeon_crawlers/enemies/potion_drop.dart';
import 'package:flutter_test/flutter_test.dart';

/// A die that always shows [roll].
class _Loaded implements Random {
  _Loaded(this.roll);

  final double roll;

  @override
  double nextDouble() => roll;

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}

void main() {
  test('a roll under the chance drops a potion', () {
    expect(dropsPotion(0.25, _Loaded(0)), isTrue);
    expect(dropsPotion(0.25, _Loaded(0.249)), isTrue);
  });

  test('a roll at or over the chance drops nothing', () {
    expect(dropsPotion(0.25, _Loaded(0.25)), isFalse);
    expect(dropsPotion(0.25, _Loaded(0.99)), isFalse);
  });

  test('a chance of 0 never drops and a chance of 1 always does', () {
    final random = Random(7);
    for (var i = 0; i < 200; i++) {
      expect(dropsPotion(0, random), isFalse);
      expect(dropsPotion(1, random), isTrue);
    }
  });

  test('the same seed gives the same drops', () {
    List<bool> drops(int seed) {
      final random = Random(seed);
      return [for (var i = 0; i < 50; i++) dropsPotion(0.25, random)];
    }

    expect(drops(2026), drops(2026));
  });

  test('about one enemy in four drops at a chance of 0.25', () {
    final random = Random(1);
    var drops = 0;
    for (var i = 0; i < 4000; i++) {
      if (dropsPotion(0.25, random)) drops++;
    }

    expect(drops, inInclusiveRange(900, 1100));
  });
}
