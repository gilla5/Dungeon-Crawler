import 'package:dungeon_crawlers/hud/controls_hint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('with the on-screen controls shown, the hint names them', () {
    final hint = controlsHint(touchControls: true);

    expect(hint, touchControlsHint);
    expect(hint, contains('Joystick'));
    expect(hint, contains('attack'));
    expect(hint, contains('block'));
    // A phone has none of these keys.
    expect(hint, isNot(contains('WASD')));
    expect(hint, isNot(contains('Space')));
  });

  test('with the on-screen controls hidden, the hint names the keys', () {
    final hint = controlsHint(touchControls: false);

    expect(hint, keyboardControlsHint);
    expect(hint, contains('WASD'));
    expect(hint, contains('Space'));
    expect(hint, isNot(contains('Joystick')));
  });

  test('the keyboard hint names every key the game answers to in a fight', () {
    final hint = controlsHint(touchControls: false);

    // Shift or F blocks; Escape pauses.
    expect(hint, contains('Shift'));
    expect(hint, contains('block'));
    expect(hint, contains('Esc'));
    expect(hint, contains('pause'));
  });
}
