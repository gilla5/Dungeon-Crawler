import 'package:dungeon_crawlers/hud/touch_action_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/game_harness.dart';

void main() {
  late int attacks;
  late int defends;

  Future<void> pumpButtons(WidgetTester tester) async {
    attacks = 0;
    defends = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              TouchActionButtons(
                onAttack: () => attacks++,
                onDefend: () => defends++,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color fillOf(WidgetTester tester, String label) {
    final container = tester.widget<Container>(
      find.descendant(
        of: touchButton(label),
        matching: find.byType(Container),
      ),
    );
    return (container.decoration! as BoxDecoration).color!;
  }

  testWidgets('a button acts as the finger lands, not as it lifts', (
    tester,
  ) async {
    await pumpButtons(tester);

    final onAttack = await tester.startGesture(
      tester.getCenter(touchButton('Attack')),
    );
    expect(attacks, 1, reason: 'the attack waited for the finger to lift');
    await onAttack.up();
    expect(attacks, 1, reason: 'lifting the finger attacked again');

    final onDefend = await tester.startGesture(
      tester.getCenter(touchButton('Defend')),
    );
    expect(defends, 1, reason: 'the defend waited for the finger to lift');
    await onDefend.up();
    expect(defends, 1, reason: 'lifting the finger defended again');

    expect(attacks, 1, reason: 'the defend button also attacked');
  });

  testWidgets('each tap is one action', (tester) async {
    await pumpButtons(tester);

    await tester.tap(touchButton('Attack'));
    await tester.tap(touchButton('Attack'));
    await tester.tap(touchButton('Defend'));

    expect(attacks, 2);
    expect(defends, 1);
  });

  testWidgets('both buttons can be held at once', (tester) async {
    await pumpButtons(tester);

    final onDefend = await tester.startGesture(
      tester.getCenter(touchButton('Defend')),
    );
    final onAttack = await tester.startGesture(
      tester.getCenter(touchButton('Attack')),
    );
    expect(defends, 1);
    expect(attacks, 1);

    await onDefend.up();
    await onAttack.up();
  });

  testWidgets('the buttons are named for a screen reader and show no text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpButtons(tester);

    expect(
      tester.getSemantics(touchButton('Attack')),
      isSemantics(label: 'Attack', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(touchButton('Defend')),
      isSemantics(label: 'Defend', isButton: true, hasTapAction: true),
    );
    expect(find.byIcon(Icons.shield_rounded), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(Tooltip), findsNothing);

    // A screen reader activates a button without touching it.
    tester.semantics.tap(find.semantics.byLabel('Attack'));
    tester.semantics.tap(find.semantics.byLabel('Defend'));
    expect(attacks, 1);
    expect(defends, 1);

    semantics.dispose();
  });

  testWidgets('a button looks pressed while a finger is on it', (tester) async {
    await pumpButtons(tester);
    final atRest = fillOf(tester, 'Attack');

    final gesture = await tester.startGesture(
      tester.getCenter(touchButton('Attack')),
    );
    await tester.pump();
    expect(fillOf(tester, 'Attack'), isNot(atRest));
    expect(fillOf(tester, 'Defend'), isNot(fillOf(tester, 'Attack')));

    await gesture.up();
    await tester.pump();
    expect(fillOf(tester, 'Attack'), atRest);
  });

  testWidgets('a finger may lift after the buttons have gone', (tester) async {
    await pumpButtons(tester);

    // The player leaves the game, or hides the on-screen controls, with a
    // thumb still down. Flutter sends the lift to the button that was touched,
    // though it is no longer on screen.
    for (final end in ['up', 'cancel']) {
      final gesture = await tester.startGesture(
        tester.getCenter(touchButton('Attack')),
      );
      await tester.pump();
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));

      await (end == 'up' ? gesture.up() : gesture.cancel());

      expect(tester.takeException(), isNull, reason: 'on pointer $end');
      await pumpButtons(tester);
    }
  });

  testWidgets('the buttons are thumb-sized and sit at the bottom right', (
    tester,
  ) async {
    await pumpButtons(tester);
    final screen = tester.getRect(find.byType(Scaffold));
    final attack = tester.getRect(touchButton('Attack'));
    final defend = tester.getRect(touchButton('Defend'));

    expect(attack.size, const Size.square(72));
    expect(defend.size, const Size.square(56));
    expect(attack.right, screen.right - TouchActionButtons.rightMargin);
    expect(attack.bottom, screen.bottom - TouchActionButtons.bottomMargin);
    // Level with Bonfire's joystick, whose middle is 140 px above the bottom.
    expect(attack.center.dy, screen.bottom - 140);

    // The defend button is up and to the left, a clear gap away.
    expect(defend.center.dx, lessThan(attack.center.dx));
    expect(defend.center.dy, lessThan(attack.center.dy));
    final gap =
        (attack.center - defend.center).distance -
        attack.width / 2 -
        defend.width / 2;
    expect(gap, greaterThanOrEqualTo(8));
  });

  testWidgets('the buttons keep out of the unsafe edges of the screen', (
    tester,
  ) async {
    // A phone held sideways, with a notch on the right and a gesture bar.
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(800, 600),
          padding: EdgeInsets.only(right: 40, bottom: 20),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [TouchActionButtons(onAttack: () {}, onDefend: () {})],
          ),
        ),
      ),
    );

    final attack = tester.getRect(touchButton('Attack'));
    expect(attack.right, 800 - 40 - TouchActionButtons.rightMargin);
    expect(attack.bottom, 600 - 20 - TouchActionButtons.bottomMargin);
  });
}
