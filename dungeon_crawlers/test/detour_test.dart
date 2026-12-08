import 'package:dungeon_crawlers/enemies/detour.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = 1 / 60;

/// How far a body walking at 60 pixels a second means to go in a frame.
const _step = 1.0;

/// A body heading to the right, and how much of each step it really takes.
/// Down the screen is a quarter turn clockwise from its heading.
class _Walker {
  _Walker({this.homeY = 500});

  final Detour detour = Detour();
  double x = 100;
  double y = 100;

  /// Where there is room: below the body unless a test says otherwise.
  double homeY;

  /// The heading it reports. A test may turn it.
  double headingX = 1;
  double headingY = 0;

  var _frames = 0;

  /// The way the detour says to go.
  (double, double) get way => (detour.wayX, detour.wayY);

  /// Walks for [seconds], getting [share] of each step the way it was told
  /// to go. With [shuffle], it is let a pixel into a wall on one frame and
  /// put back on the next, as Bonfire does with a body pressed against one.
  /// With [creep], it slides that share of each step down the screen,
  /// along the wall, as well.
  void walk(
    double seconds, {
    double share = 1,
    bool shuffle = false,
    double creep = 0,
  }) {
    for (var t = 0.0; t < seconds - _frame / 2; t += _frame) {
      x += detour.wayX * _step * share;
      y += detour.wayY * _step * share + _step * creep;
      if (shuffle) x += _frames.isEven ? _step : -_step;
      _frames++;
      detour.walk(
        _frame,
        x: x,
        y: y,
        wanted: _step,
        headingX: headingX,
        headingY: headingY,
        homeX: 100,
        homeY: homeY,
      );
    }
  }

  /// Walks into a wall, getting nowhere, until a sidestep begins.
  void walkUntilSidestep() {
    for (var i = 0; i < 600 && !detour.isSidestepping; i++) {
      walk(_frame, share: 0);
    }
    expect(detour.isSidestepping, isTrue, reason: 'it never stepped aside');
  }

  /// Walks freely until the sidestep under way is over.
  void walkUntilStraight() {
    for (var i = 0; i < 600 && detour.isSidestepping; i++) {
      walk(_frame);
    }
    expect(detour.isSidestepping, isFalse, reason: 'it never went straight');
  }

  /// Puts the body back where it was at the start, as a body that has slid
  /// back along a wall is.
  void slideBack() {
    x = 100;
    y = 100;
  }
}

/// Long enough for a body that is blocked from its first step to be found
/// out: the frame the watch starts on, the watch itself, and a frame to
/// spare.
const _foundOut = Detour.patience + 3 * _frame;

const _ahead = (1.0, 0.0);
const _down = (0.0, 1.0);
const _up = (0.0, -1.0);

void main() {
  test('a body that gets where it means to goes straight on', () {
    final body = _Walker()..walk(5);

    expect(body.detour.isSidestepping, isFalse);
    expect(body.way, _ahead);
    expect(body.x, closeTo(100 + 5 * 60, 1.5));
  });

  test('going straight, it follows its heading as that turns', () {
    final body = _Walker()..walk(1);
    body
      ..headingX = 0.6
      ..headingY = 0.8
      ..walk(_frame);

    expect(body.way, (0.6, 0.8));
  });

  test('a body sliding along a wall, gaining slowly on its target, is not '
      'blocked', () {
    final body = _Walker()..walk(5, share: 0.3);

    expect(body.detour.isSidestepping, isFalse);
  });

  test('a bump shorter than its patience does not turn it', () {
    final body = _Walker()
      ..walk(Detour.patience / 2, share: 0)
      ..walk(Detour.patience)
      ..walk(Detour.patience / 2, share: 0)
      ..walk(Detour.patience);

    expect(body.detour.isSidestepping, isFalse);
  });

  test('a body pressed flat against something for as long as its patience '
      'steps sideways, to the side that home is on', () {
    for (final (homeY, sideways) in [(500.0, _down), (-500.0, _up)]) {
      final body = _Walker(homeY: homeY)
        ..walk(Detour.patience - 0.05, share: 0);
      expect(body.detour.isSidestepping, isFalse);

      body.walk(0.1, share: 0);

      expect(body.detour.isSidestepping, isTrue);
      expect(body.way, sideways);
    }
  });

  test('a blocked body that is creeping along the wall steps the way it '
      'is creeping, wherever home is', () {
    for (final (creep, sideways) in [(0.15, _down), (-0.15, _up)]) {
      for (final homeY in [500.0, -500.0]) {
        final body = _Walker(homeY: homeY)
          ..walk(_foundOut, share: 0, creep: creep);

        expect(body.detour.isSidestepping, isTrue);
        expect(body.way, sideways, reason: 'creep $creep, home $homeY');
      }
    }
  });

  test('a body shuffling a pixel in and out of a wall is blocked: that is '
      'how Bonfire holds one against it', () {
    final body = _Walker()..walk(_foundOut, share: 0, shuffle: true);

    expect(body.detour.isSidestepping, isTrue);
    expect(body.way, _down);
  });

  test('the sidestep lasts its length, then the body goes straight again', () {
    final body = _Walker()..walk(_foundOut, share: 0);
    expect(body.way, _down);

    body.walk(Detour.length - 0.1);
    expect(body.way, _down);
    body.walk(0.2);

    expect(body.detour.isSidestepping, isFalse);
    expect(body.way, _ahead);
    // It went a sidestep's length down the wall meanwhile.
    expect(body.y, closeTo(100 + Detour.length * 60, 3));
  });

  test('a sidestep keeps to its line while the heading turns, as it does '
      'when the body moves along a wall with its target beyond', () {
    final body = _Walker()..walk(_foundOut, share: 0);
    expect(body.way, _down);

    body
      ..headingX = 0.6
      ..headingY = -0.8
      ..walk(Detour.length / 2);

    expect(body.way, _down);
  });

  test('a sidestep that is blocked itself is given up for the straight '
      'way: it has met a wall, and may have passed the opening', () {
    final body = _Walker()..walkUntilSidestep();
    body.walk(0.2);
    expect(body.way, _down);

    // In mid-stride the stretch being watched began before the wall, so
    // it takes until the end of the next one.
    body.walk(2 * Detour.patience, share: 0);

    expect(body.detour.isSidestepping, isFalse);
    expect(body.way, _ahead);
  });

  test('pressed flat again where the last sidestep began, it goes the '
      'other way: that one did not get it round', () {
    final body = _Walker()..walkUntilSidestep();
    expect(body.way, _down);

    body
      ..walkUntilStraight()
      ..slideBack()
      ..walkUntilSidestep();
    expect(body.way, _up);

    // And if that was not enough either, back the first way.
    body
      ..walkUntilStraight()
      ..slideBack()
      ..walkUntilSidestep();
    expect(body.way, _down);
  });

  test('pressed flat somewhere else, it goes to the side home is on, as at '
      'first', () {
    final body = _Walker()
      ..walkUntilSidestep()
      ..walkUntilStraight()
      ..walk(1);
    expect(body.x, greaterThan(100 + Detour.sameSpot));

    body.walkUntilSidestep();

    expect(body.way, _down);
  });

  test('a body that stops to do something else ends its sidestep, and '
      'standing is never taken for being blocked', () {
    final body = _Walker()..walkUntilSidestep();

    body.detour.stand();
    expect(body.detour.isSidestepping, isFalse);
    for (var i = 0; i < 300; i++) {
      body.detour.stand();
    }
    expect(body.detour.isSidestepping, isFalse);

    // Walking again, it is watched from where it now is.
    body.walk(Detour.patience - 0.05, share: 0);
    expect(body.detour.isSidestepping, isFalse);
    expect(body.way, _ahead);
  });

  test('a sidestep cut short where it began counts as one that did not '
      'get the body round', () {
    final body = _Walker()..walkUntilSidestep();
    expect(body.way, _down);
    body.detour.stand();

    body.walkUntilSidestep();

    expect(body.way, _up);
  });

  test('a body told to go nowhere, as one held at the edge of its room is, '
      'is not blocked', () {
    final body = _Walker();
    for (var i = 0; i < 300; i++) {
      body.detour.walk(
        _frame,
        x: 100,
        y: 100,
        wanted: 0,
        headingX: 1,
        headingY: 0,
        homeX: 100,
        homeY: 500,
      );
    }

    expect(body.detour.isSidestepping, isFalse);
  });

  test('one way or the other, a sidestep carries the Forge Warden past the '
      'end of a pillar', () {
    // A pillar is two tiles long and the boss's body is 24 tall, so the
    // pillar is in its way along 72 pixels: from anywhere against it, one
    // end is within 36.
    expect(Detour.length * 62, greaterThan(36));
  });
}
