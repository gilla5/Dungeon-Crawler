import 'package:dungeon_crawlers/hud/hud_messages.dart';
import 'package:flutter_test/flutter_test.dart';

// testWidgets for its clock: the timers run on the test's time, which
// tester.pump moves on. A timer still pending at the end fails the test.
void main() {
  const shown = HudMessages.shownFor;
  const aMoment = Duration(milliseconds: 1);

  /// A fresh [HudMessages], disposed at the end of the test. The run is
  /// still going for it unless [runOver] says otherwise.
  HudMessages messagesFor({bool Function()? runOver}) {
    final messages = HudMessages(
      mayGoOn: () => !(runOver?.call() ?? false),
    );
    addTearDown(messages.dispose);
    return messages;
  }

  testWidgets('starts empty', (tester) async {
    expect(messagesFor().current, isNull);
  });

  testWidgets('shows a line for two seconds, then nothing', (tester) async {
    final messages = messagesFor();
    messages.show('Picked up Health Potion');
    expect(messages.current, 'Picked up Health Potion');

    await tester.pump(shown - aMoment);
    expect(messages.current, 'Picked up Health Potion');

    await tester.pump(aMoment);
    expect(messages.current, isNull);
  });

  testWidgets('tells its listeners of every change', (tester) async {
    final messages = messagesFor();
    var told = 0;
    messages.addListener(() => told++);

    messages.show('a');
    expect(told, 1);
    await tester.pump(shown);
    expect(told, 2);
  });

  testWidgets('a new line takes the place of the old and has two seconds '
      'of its own', (tester) async {
    final messages = messagesFor();
    messages.show('first');
    await tester.pump(const Duration(seconds: 1));
    messages.show('second');

    await tester.pump(shown - aMoment);
    expect(messages.current, 'second');
    await tester.pump(aMoment);
    expect(messages.current, isNull);
  });

  testWidgets('a line to follow comes after the first has had its time', (
    tester,
  ) async {
    final messages = messagesFor();
    messages.show('The exit is open.', followedBy: 'Level 3!');

    await tester.pump(shown);
    expect(messages.current, 'Level 3!');
    await tester.pump(shown);
    expect(messages.current, isNull);
  });

  testWidgets('a line shown meanwhile puts off what was to follow, and '
      'does not lose it', (tester) async {
    final messages = messagesFor();
    messages.show('The exit is open.', followedBy: 'Level 3!');
    await tester.pump(const Duration(seconds: 1));
    messages.show('Picked up Health Potion');

    await tester.pump(shown - aMoment);
    expect(messages.current, 'Picked up Health Potion');
    await tester.pump(aMoment);
    expect(messages.current, 'Level 3!');
    await tester.pump(shown);
    expect(messages.current, isNull);
  });

  testWidgets('dropWaiting forgets what was to follow and leaves the line '
      'on screen', (tester) async {
    final messages = messagesFor();
    messages.show('The exit is open.', followedBy: 'Level 3!');
    messages.dropWaiting();
    expect(messages.current, 'The exit is open.');

    await tester.pump(shown);
    expect(messages.current, isNull);
  });

  testWidgets('nothing waiting is shown once the run is over', (
    tester,
  ) async {
    var over = false;
    final messages = messagesFor(runOver: () => over);
    messages.show('The exit is open.', followedBy: 'Level 3!');
    over = true;

    await tester.pump(shown);
    expect(messages.current, isNull);
    await tester.pump(shown);
    expect(messages.current, isNull);
  });

  testWidgets('clear empties the line at once and forgets what was '
      'waiting', (tester) async {
    final messages = messagesFor();
    messages.show('The exit is open.', followedBy: 'Level 3!');
    messages.clear();
    expect(messages.current, isNull);

    await tester.pump(shown * 3);
    expect(messages.current, isNull);
  });

  testWidgets('a line still on screen when it is disposed leaves no timer', (
    tester,
  ) async {
    // Not messagesFor: disposed here, before the test checks its timers.
    HudMessages(mayGoOn: () => true)
      ..show('a', followedBy: 'b')
      ..dispose();
  });
}
