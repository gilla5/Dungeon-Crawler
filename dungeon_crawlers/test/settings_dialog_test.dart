import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final controller = GameSettingsController.instance;

  setUp(() {
    controller.update(
      const GameSettings(brightness: 0.9, showVirtualJoystick: false),
    );
  });
  tearDown(controller.resetToDefaults);

  Future<void> openDialog(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const SettingsDialog(),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  bool joystickSwitchShown(WidgetTester tester) {
    return tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;
  }

  testWidgets('RESET changes nothing if the dialog is closed without saving', (
    tester,
  ) async {
    await openDialog(tester);

    await tester.tap(find.text('RESET'));
    await tester.pump();
    expect(controller.value.brightness, 0.9);
    expect(controller.value.showVirtualJoystick, isFalse);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsDialog), findsNothing);
    expect(controller.value.brightness, 0.9);
    expect(controller.value.showVirtualJoystick, isFalse);
  });

  testWidgets('RESET then SAVE & CLOSE applies the defaults', (tester) async {
    await openDialog(tester);
    expect(joystickSwitchShown(tester), isFalse);

    await tester.tap(find.text('RESET'));
    await tester.pump();
    // The dialog shows the defaults it is about to save.
    expect(joystickSwitchShown(tester), isTrue);

    await tester.tap(find.text('SAVE & CLOSE'));
    await tester.pumpAndSettle();
    expect(controller.value.brightness, 0.6);
    expect(controller.value.showVirtualJoystick, isTrue);
  });
}
