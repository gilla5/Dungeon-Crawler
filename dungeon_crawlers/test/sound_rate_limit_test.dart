import 'package:dungeon_crawlers/audio/sound_rate_limit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the first start of a sound is allowed', () {
    final limit = SoundRateLimit<String>();

    expect(limit.allows('hit', now: 0, gap: 0.1), isTrue);
  });

  test('a second start in the same instant is refused, and so is every '
      'other until the gap has passed', () {
    final limit = SoundRateLimit<String>();
    // An eighth of a second: times that a double holds exactly.
    limit.allows('hit', now: 5, gap: 0.125);

    expect(limit.allows('hit', now: 5, gap: 0.125), isFalse);
    expect(limit.allows('hit', now: 5.0625, gap: 0.125), isFalse);
    expect(limit.allows('hit', now: 5.124, gap: 0.125), isFalse);
    expect(limit.allows('hit', now: 5.125, gap: 0.125), isTrue);
  });

  test('the gap is counted from the last start that was allowed: a sound '
      'asked for all the time still plays once a gap', () {
    final limit = SoundRateLimit<String>();
    var started = 0;

    // Sixty times a second for a second, with a gap of five frames and a
    // bit: every sixth frame gets through.
    for (var frame = 0; frame < 60; frame++) {
      if (limit.allows('hit', now: frame / 60, gap: 0.09)) started++;
    }

    expect(started, 10);
  });

  test('each sound has its own gap', () {
    final limit = SoundRateLimit<String>();
    limit.allows('hit', now: 1, gap: 0.1);

    expect(limit.allows('death', now: 1, gap: 0.1), isTrue);
    expect(limit.allows('hit', now: 1, gap: 0.1), isFalse);
    expect(limit.allows('death', now: 1, gap: 0.1), isFalse);
  });

  test('a sound with no gap is never refused', () {
    final limit = SoundRateLimit<String>();

    expect(limit.allows('victory', now: 2, gap: 0), isTrue);
    expect(limit.allows('victory', now: 2, gap: 0), isTrue);
  });

  test('a clock that starts again does not silence a sound', () {
    final limit = SoundRateLimit<String>();
    limit.allows('hit', now: 1000, gap: 0.1);

    expect(limit.allows('hit', now: 0.5, gap: 0.1), isTrue);
    expect(limit.allows('hit', now: 0.55, gap: 0.1), isFalse);
  });
}
