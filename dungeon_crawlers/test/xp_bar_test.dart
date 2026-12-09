import 'package:dungeon_crawlers/hud/xp_bar.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  double fill(WidgetTester tester) {
    return tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;
  }

  /// Shows the level and the bar for [progress], beside a widget that
  /// counts how often it is built into [builds].
  Future<void> pumpHud(
    WidgetTester tester,
    HeroProgress progress, {
    List<int>? builds,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Builder(
              builder: (context) {
                builds?.add(1);
                return const SizedBox();
              },
            ),
            LevelLabel(progress: progress),
            XpBar(progress: progress),
          ],
        ),
      ),
    );
  }

  testWidgets('a new hero is LV 1 with an empty bar', (tester) async {
    await pumpHud(tester, HeroProgress());

    expect(find.text('LV 1'), findsOneWidget);
    expect(fill(tester), 0);
  });

  testWidgets('the bar fills with the experience towards the next level, '
      'and empties as the level is gained', (tester) async {
    final progress = HeroProgress();
    await pumpHud(tester, progress);

    progress.gainXp(20);
    await tester.pump();
    expect(fill(tester), closeTo(20 / 50, 1e-9));
    expect(find.text('LV 1'), findsOneWidget);

    progress.gainXp(30);
    await tester.pump();
    expect(fill(tester), 0);
    expect(find.text('LV 2'), findsOneWidget);
    expect(find.text('LV 1'), findsNothing);

    progress.gainXp(75);
    await tester.pump();
    expect(fill(tester), closeTo(75 / 100, 1e-9));
  });

  testWidgets('follow a restore back to an earlier level', (tester) async {
    final progress = HeroProgress()..gainXp(60);
    final start = progress.snapshot();
    await pumpHud(tester, progress);
    progress.gainXp(500);
    await tester.pump();
    expect(find.text('LV 5'), findsOneWidget);

    progress.restore(start);
    await tester.pump();

    expect(find.text('LV 2'), findsOneWidget);
    expect(fill(tester), closeTo(10 / 100, 1e-9));
  });

  testWidgets('at the highest level the bar is full', (tester) async {
    await pumpHud(tester, HeroProgress(level: HeroProgress.maxLevel));

    expect(find.text('LV 8'), findsOneWidget);
    expect(fill(tester), 1);
  });

  testWidgets('redraw themselves and nothing beside them', (tester) async {
    final progress = HeroProgress();
    final builds = <int>[];
    await pumpHud(tester, progress, builds: builds);
    expect(builds, hasLength(1));

    progress.gainXp(10);
    await tester.pump();
    progress.gainXp(150);
    await tester.pump();

    expect(find.text('LV 3'), findsOneWidget);
    expect(builds, hasLength(1));
  });

  testWidgets('the bar is thin, shows no numbers, and tells a screen reader '
      'the share', (tester) async {
    final progress = HeroProgress()..gainXp(20);
    await pumpHud(tester, progress);

    expect(tester.getSize(find.byType(XpBar)), const Size(120, 3));
    expect(
      find.descendant(of: find.byType(XpBar), matching: find.byType(Text)),
      findsNothing,
    );
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.semanticsLabel, 'Experience towards the next level');
    expect(bar.semanticsValue, '40%');
  });
}
