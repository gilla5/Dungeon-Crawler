import 'dart:async';

import 'package:dungeon_crawlers/main.dart';
import 'package:dungeon_crawlers/menu/continue_button.dart';
import 'package:dungeon_crawlers/save/game_saves.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:dungeon_crawlers/save/save_store.dart';
import 'package:dungeon_crawlers/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A knight who has reached The Molten Depths at level 3, as a save holds
/// him.
const _knightInTheDepths = RunSave(
  heroId: 'dark_knight',
  dungeonIndex: 1,
  potions: 2,
  weaponIds: ['ember_blade'],
  equippedWeaponId: 'ember_blade',
  level: 3,
  xp: 40,
);

const _knightSummary = 'Dark Knight · The Molten Depths · LV 3';

const _portrait = Size(360, 640);
const _landscape = Size(640, 360);

/// A store holding [run] as the game saves it.
MemorySaveStore _storeWith(RunSave run) {
  return MemorySaveStore({GameSaves.runKey: run.encode()});
}

/// A store that answers a read only when the test lets it.
class _WaitingStore extends MemorySaveStore {
  _WaitingStore(super.initial);

  final Completer<void> _answer = Completer<void>();

  void answer() => _answer.complete();

  @override
  Future<String?> read(String key) async {
    await _answer.future;
    return super.read(key);
  }
}

/// A store in which everything fails.
class _BrokenStore implements SaveStore {
  @override
  Future<String?> read(String key) => throw StateError('broken');

  @override
  Future<void> write(String key, String value) => throw StateError('broken');

  @override
  Future<void> delete(String key) => throw StateError('broken');
}

void main() {
  tearDown(() {
    GameSettingsController.instance.resetToDefaults();
    gameSaves = GameSaves(MemorySaveStore());
  });

  /// Makes the screen [size], in logical pixels, for this test.
  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Starts the app on [store], as far as its first frame: the save has
  /// been asked for and not yet answered.
  Future<void> startApp(WidgetTester tester, SaveStore store) async {
    gameSaves = GameSaves(store);
    await tester.pumpWidget(const MyApp());
  }

  /// Starts the app on [store] and lets the save be read.
  Future<void> startAppAndRead(WidgetTester tester, SaveStore store) async {
    await startApp(tester, store);
    await tester.pump();
    await tester.pump();
  }

  Rect rectOf(WidgetTester tester, String label) {
    return tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(SizedBox)).first,
    );
  }

  group('with nothing saved, the start screen', () {
    testWidgets('has PLAY on its first frame and never offers CONTINUE', (
      tester,
    ) async {
      await startApp(tester, MemorySaveStore());
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);

      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
      expect(find.byType(ContinueButton), findsNothing);
    });
  });

  group('with a run saved, the start screen', () {
    testWidgets('has PLAY on its first frame, and CONTINUE once the save '
        'has been read', (tester) async {
      await startApp(tester, _storeWith(_knightInTheDepths));
      expect(find.text('PLAY'), findsOneWidget);

      await tester.pump();
      await tester.pump();

      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsOneWidget);
    });

    testWidgets('says whose run CONTINUE continues, where, and at what level', (
      tester,
    ) async {
      await startAppAndRead(tester, _storeWith(_knightInTheDepths));

      expect(find.text(_knightSummary), findsOneWidget);
    });

    testWidgets('says so for another hero in the first dungeon', (tester) async {
      await startAppAndRead(
        tester,
        _storeWith(const RunSave(heroId: 'blood_monster', dungeonIndex: 0)),
      );

      expect(
        find.text('Blood Monster · The Night Vault · LV 1'),
        findsOneWidget,
      );
    });

    testWidgets('puts CONTINUE above PLAY, first of the buttons', (
      tester,
    ) async {
      await startAppAndRead(tester, _storeWith(_knightInTheDepths));

      final continueButton = tester.getRect(find.byType(ContinueButton));
      final play = rectOf(tester, 'PLAY');
      expect(continueButton.bottom, lessThan(play.top));
      expect(continueButton.center.dx, moreOrLessEquals(play.center.dx));
      expect(play.bottom, lessThan(rectOf(tester, 'SETTINGS').top));
    });

    testWidgets('offers a run whose save was damaged but could be put right', (
      tester,
    ) async {
      await startAppAndRead(
        tester,
        MemorySaveStore({
          GameSaves.runKey:
              '{"version": 1, "hero": "orc", "dungeon": 1, "potions": -4, '
              '"weapons": ["bow"], "equipped": "bow", "level": 99}',
        }),
      );

      expect(find.text('CONTINUE'), findsOneWidget);
      expect(
        find.text('Orc · The Molten Depths · LV 8'),
        findsOneWidget,
      );
    });
  });

  group('the start screen does not offer CONTINUE for', () {
    const noRun = {
      'a save that is not JSON': 'not json',
      'a save cut short': '{"version": 1, "hero": "dark_kni',
      'a save that is not an object': '["dark_knight", 1]',
      'a save from a newer build':
          '{"version": 2, "hero": "dark_knight", "dungeon": 1}',
      'a hero there is not': '{"version": 1, "hero": "wizard", "dungeon": 1}',
      'a dungeon there is not':
          '{"version": 1, "hero": "dark_knight", "dungeon": 2}',
      'an empty save': '',
    };

    for (final MapEntry(key: what, value: source) in noRun.entries) {
      testWidgets(what, (tester) async {
        await startAppAndRead(
          tester,
          MemorySaveStore({GameSaves.runKey: source}),
        );

        expect(find.text('PLAY'), findsOneWidget);
        expect(find.text('CONTINUE'), findsNothing);
      });
    }
  });

  group('PLAY does not move when CONTINUE appears', () {
    for (final size in [const Size(800, 600), _portrait, _landscape]) {
      testWidgets('on a ${size.width.toInt()}x${size.height.toInt()} screen', (
        tester,
      ) async {
        useScreen(tester, size);
        final store = _WaitingStore({
          GameSaves.runKey: _knightInTheDepths.encode(),
        });
        await startApp(tester, store);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('CONTINUE'), findsNothing);
        final before = {
          for (final label in ['PLAY', 'SETTINGS', 'CHARACTERS'])
            label: rectOf(tester, label),
        };

        // The store answers late, with a finger already on its way.
        store.answer();
        await tester.pump();
        await tester.pump();

        expect(find.text('CONTINUE'), findsOneWidget);
        for (final label in before.keys) {
          expect(rectOf(tester, label), before[label], reason: label);
        }
        // And CONTINUE has not come up under any of them.
        final continueButton = tester.getRect(find.byType(ContinueButton));
        for (final label in before.keys) {
          expect(
            continueButton.overlaps(before[label]!),
            isFalse,
            reason: label,
          );
        }
      });
    }

    testWidgets('and the screen without a save is laid out as the screen '
        'with one, less the button', (tester) async {
      await startAppAndRead(tester, MemorySaveStore());
      final without = rectOf(tester, 'PLAY');

      await tester.pumpWidget(const SizedBox());
      await startAppAndRead(tester, _storeWith(_knightInTheDepths));

      expect(rectOf(tester, 'PLAY'), without);
    });
  });

  group('the start screen fits', () {
    for (final (name, size) in [
      ('a phone held upright', _portrait),
      ('a phone on its side', _landscape),
    ]) {
      for (final saved in [true, false]) {
        final what = saved ? 'with CONTINUE showing' : 'with nothing saved';

        testWidgets('$name, $what', (tester) async {
          useScreen(tester, size);
          await startAppAndRead(
            tester,
            saved ? _storeWith(_knightInTheDepths) : MemorySaveStore(),
          );
          // An overflow would have been reported by now, and fails the test.
          expect(tester.takeException(), isNull);
          expect(find.byType(ContinueButton), saved ? findsOneWidget : findsNothing);

          final screen = Offset.zero & size;
          final buttons = [
            if (saved) tester.getRect(find.byType(ContinueButton)),
            for (final label in ['PLAY', 'SETTINGS', 'CHARACTERS'])
              rectOf(tester, label),
          ];
          for (final button in buttons) {
            expect(
              screen.contains(button.topLeft) &&
                  screen.contains(button.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: '$button is not wholly on the screen',
            );
            // Not shrunk to fit: still a full-sized thing to press.
            expect(button.width, 270);
            expect(button.height, greaterThanOrEqualTo(54));
          }
          for (var i = 1; i < buttons.length; i++) {
            expect(buttons[i - 1].bottom, lessThanOrEqualTo(buttons[i].top));
          }
          for (final text in ['DUNGEON', 'CRAWLERS']) {
            final title = tester.getRect(find.text(text));
            expect(screen.contains(title.topLeft), isTrue, reason: text);
            expect(
              screen.contains(title.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: text,
            );
          }
        });
      }
    }

    testWidgets('the longest thing CONTINUE can say inside the button', (
      tester,
    ) async {
      useScreen(tester, _portrait);
      await startAppAndRead(
        tester,
        _storeWith(
          const RunSave(heroId: 'blood_monster', dungeonIndex: 1, level: 8),
        ),
      );

      final button = tester.getRect(find.byType(ContinueButton));
      final summary = tester.getRect(
        find.text('Blood Monster · The Molten Depths · LV 8'),
      );
      expect(tester.takeException(), isNull);
      expect(button.contains(summary.topLeft), isTrue);
      expect(button.contains(summary.bottomRight), isTrue);
    });
  });

  group('a store that is slow or broken', () {
    testWidgets('leaves the menu usable while the save is still being read', (
      tester,
    ) async {
      final store = _WaitingStore({});
      await startApp(tester, store);
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('PLAY'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('SELECT A DUNGEON'), findsOneWidget);
      store.answer();
      await tester.pump();
    });

    testWidgets('that never answers costs CONTINUE and nothing else', (
      tester,
    ) async {
      final store = _WaitingStore({
        GameSaves.runKey: _knightInTheDepths.encode(),
      });
      await startApp(tester, store);

      // Past the time a read is given.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);
    });

    testWidgets('in which everything fails leaves the app usable', (
      tester,
    ) async {
      await startAppAndRead(tester, _BrokenStore());
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('CONTINUE'), findsNothing);

      // The settings open, change and close. The background never stops
      // moving, so the screen is run for a while and not until it is still.
      await tester.tap(find.text('SETTINGS'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.text('SAVE & CLOSE'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SettingsDialog), findsNothing);
      expect(
        GameSettingsController.instance.value.showVirtualJoystick,
        isFalse,
      );

      // And the way to a new run is open, with no warning about a saved
      // one: there is none.
      await tester.tap(find.text('PLAY'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('The Night Vault'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('ENTER THE DUNGEON'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('choosing a hero for a new run', () {
    /// Shows the hero selection for the first dungeon on [store].
    Future<void> showSelection(WidgetTester tester, SaveStore store) async {
      gameSaves = GameSaves(store);
      await tester.pumpWidget(
        const MaterialApp(home: CharacterSelectionScreen(levelIndex: 0)),
      );
      await tester.pump();
    }

    testWidgets('warns that the saved run will be replaced, and says which', (
      tester,
    ) async {
      final store = _storeWith(_knightInTheDepths);
      await showSelection(tester, store);

      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Start a new run?'), findsOneWidget);
      expect(find.textContaining(_knightSummary), findsOneWidget);
      expect(find.text('START NEW RUN'), findsOneWidget);
      // Nothing has been replaced by asking.
      expect(store.data[GameSaves.runKey], _knightInTheDepths.encode());
    });

    testWidgets('keeps the saved run and stays put on CANCEL', (tester) async {
      final store = _storeWith(_knightInTheDepths);
      await showSelection(tester, store);
      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('CANCEL'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Start a new run?'), findsNothing);
      expect(find.byType(GamePage), findsNothing);
      expect(find.textContaining('ENTER THE DUNGEON'), findsOneWidget);
      expect(store.data[GameSaves.runKey], _knightInTheDepths.encode());

      // And the button still works: it asks again.
      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Start a new run?'), findsOneWidget);
    });

    for (final (name, size) in [
      ('a phone held upright', _portrait),
      ('a phone on its side', _landscape),
    ]) {
      testWidgets('asks on $name with the whole question on the screen', (
        tester,
      ) async {
        useScreen(tester, size);
        await showSelection(tester, _storeWith(_knightInTheDepths));

        await tester.tap(find.textContaining('ENTER THE DUNGEON'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        // An overflow would have been reported by now, and fails the test.
        expect(tester.takeException(), isNull);
        final screen = Offset.zero & size;
        for (final text in ['Start a new run?', 'CANCEL', 'START NEW RUN']) {
          final rect = tester.getRect(find.text(text));
          expect(
            screen.contains(rect.topLeft) &&
                screen.contains(rect.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: '$text is not wholly on the screen',
          );
        }
      });
    }

    group('on a phone on its side', () {
      // What the system keeps of the screen for itself: a status bar, and
      // with it a gesture bar below or a row of buttons at the side.
      const bars = {
        'a status bar': FakeViewPadding(top: 24),
        'a status bar and a gesture bar': FakeViewPadding(top: 24, bottom: 24),
        'a status bar and buttons at the side': FakeViewPadding(
          top: 24,
          right: 48,
        ),
      };

      /// Makes the screen [size] less [taken], which the system has.
      void useScreenWith(WidgetTester tester, Size size, FakeViewPadding taken) {
        useScreen(tester, size);
        tester.view.padding = taken;
        tester.view.viewPadding = taken;
      }

      /// What is left of a screen [size] under the title bar and clear of
      /// [taken].
      Rect roomOn(Size size, FakeViewPadding taken) {
        return Rect.fromLTRB(
          taken.left,
          taken.top + kToolbarHeight,
          size.width - taken.right,
          size.height - taken.bottom,
        );
      }

      for (final size in [_landscape, const Size(800, 360)]) {
        for (final MapEntry(key: what, value: taken) in bars.entries) {
          final where = '${size.width.toInt()}x${size.height.toInt()} with $what';

          testWidgets('at $where, shows heroes to choose from and the whole '
              'button, and takes a tap on each', (tester) async {
            useScreenWith(tester, size, taken);
            await showSelection(tester, _storeWith(_knightInTheDepths));
            // An overflow would have been reported by now, and fails the
            // test.
            expect(tester.takeException(), isNull);
            final room = roomOn(size, taken);

            // The hero chosen to begin with and the next are there whole,
            // name and all, and not under anything.
            for (final hero in ['DARK KNIGHT', 'SOLDIER']) {
              final name = tester.getRect(find.text(hero).first);
              expect(
                room.contains(name.topLeft) && room.contains(name.bottomRight),
                isTrue,
                reason: '$hero at $name is not wholly in $room',
              );
            }
            expect(find.text('SOLDIER').hitTestable(), findsOneWidget);
            final roster = tester.getRect(find.byType(GridView));
            expect(roster.height, greaterThanOrEqualTo(120));

            await tester.tap(find.text('SOLDIER'));
            await tester.pump();
            expect(find.text('ENTER THE DUNGEON (SOLDIER)'), findsOneWidget);

            final button = tester.getRect(find.byType(ElevatedButton));
            expect(button.height, 56);
            expect(
              room.contains(button.topLeft) &&
                  room.contains(button.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: 'the button at $button is not wholly in $room',
            );
            expect(roster.overlaps(button), isFalse);

            // In the middle of the button, where a thumb lands.
            await tester.tapAt(button.center);
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            expect(find.text('Start a new run?'), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }

      testWidgets('lets the roster be scrolled to the last hero, who can '
          'then be chosen', (tester) async {
        useScreenWith(tester, _landscape, const FakeViewPadding(top: 24));
        await showSelection(tester, MemorySaveStore());
        final last = find.text('BLOOD MONSTER');

        await tester.scrollUntilVisible(
          last,
          40,
          scrollable: find.descendant(
            of: find.byType(GridView),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pump();
        await tester.tap(last);
        await tester.pump();

        expect(find.text('ENTER THE DUNGEON (BLOOD MONSTER)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('says which dungeon and shows the chosen hero', (tester) async {
        useScreenWith(tester, _landscape, const FakeViewPadding(top: 24));
        await showSelection(tester, MemorySaveStore());

        expect(find.text('LOCATION: THE NIGHT VAULT'), findsOneWidget);
        expect(find.text('ATK').hitTestable(), findsOneWidget);
        // The chosen hero is named on his tile and again beside the roster.
        expect(find.text('DARK KNIGHT'), findsNWidgets(2));
      });
    });

    testWidgets('on a phone held upright, has the roster above the chosen '
        'hero and the button across the bottom, as it always had', (
      tester,
    ) async {
      useScreen(tester, _portrait);
      await showSelection(tester, MemorySaveStore());

      expect(tester.takeException(), isNull);
      final roster = tester.getRect(find.byType(GridView));
      final button = tester.getRect(find.byType(ElevatedButton));
      expect(roster, const Rect.fromLTRB(16, 201, 344, 449));
      expect(button, const Rect.fromLTRB(16, 568, 344, 624));
      // Two heroes to a row: their names stand on one line.
      expect(
        tester.getRect(find.text('SOLDIER')).bottom,
        moreOrLessEquals(
          tester.getRect(find.text('DARK KNIGHT').first).bottom,
          epsilon: 2,
        ),
      );
    });

    testWidgets('on a tablet on its side, is laid out as on a phone held '
        'upright', (tester) async {
      useScreen(tester, const Size(1280, 800));
      await showSelection(tester, MemorySaveStore());

      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(GridView)),
        const Rect.fromLTRB(16, 165, 1264, 609),
      );
      expect(
        tester.getRect(find.byType(ElevatedButton)),
        const Rect.fromLTRB(16, 728, 1264, 784),
      );
    });

    testWidgets('asks once however often the button is tapped while the '
        'save is being read', (tester) async {
      final store = _WaitingStore({
        GameSaves.runKey: _knightInTheDepths.encode(),
      });
      await showSelection(tester, store);

      // Both taps land on the button: nothing has opened over it yet.
      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.textContaining('ENTER THE DUNGEON'));
      store.answer();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Start a new run?'), findsOneWidget);
      // One CANCEL closes all there is of it.
      await tester.tap(find.text('CANCEL'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Start a new run?'), findsNothing);
    });
  });
}
