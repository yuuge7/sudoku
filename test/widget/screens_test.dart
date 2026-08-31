import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/app_settings.dart';
import 'package:sudoku/screens/home/home_screen.dart';
import 'package:sudoku/screens/settings/settings_screen.dart';
import 'package:sudoku/screens/stats/stats_screen.dart';
import 'package:sudoku/theme/widgets/brutal_widgets.dart';

import '../helpers.dart';

void main() {
  late Directory dir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
    await HiveBoxes.box(HiveBoxes.settings)
        .put('settings', const AppSettings(haptics: false).toJson());
  });

  tearDown(() => closeTestHive(dir));

  testWidgets('home lists every difficulty and the daily tile', (tester) async {
    await tester.pumpWidget(wrapForTest(const HomeScreen()));
    await tester.pump();

    expect(find.text('SUDOKU'), findsOneWidget);
    for (final label in ['CASUAL', 'EASY', 'MEDIUM', 'HARD', 'BRUTAL']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('TODAY IS WAITING'), findsOneWidget);
  });

  testWidgets('home hides Continue until a game is saved', (tester) async {
    await tester.pumpWidget(wrapForTest(const HomeScreen()));
    await tester.pump();

    expect(find.text('CONTINUE'), findsNothing);
  });

  testWidgets('stats shows the empty state before any game', (tester) async {
    await tester.pumpWidget(wrapForTest(const StatsScreen()));
    await tester.pump();

    expect(find.text('NOTHING HERE YET. GO SOLVE SOMETHING.'), findsOneWidget);
    expect(find.text('ACHIEVEMENTS'), findsOneWidget);
  });

  testWidgets('settings toggles persist through the repository', (
    tester,
  ) async {
    // Tall surface so the whole settings list is laid out and tappable.
    await tester.binding.setSurfaceSize(const Size(600, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrapForTest(const SettingsScreen()));
    await tester.pump();

    final toggle = find.widgetWithText(BrutalToggle, 'SHOW TIMER');
    expect(toggle, findsOneWidget);
    expect(tester.widget<BrutalToggle>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pump();

    expect(tester.widget<BrutalToggle>(toggle).value, isFalse);
    final stored = HiveBoxes.box(
      HiveBoxes.settings,
    ).get('settings') as Map<dynamic, dynamic>;
    expect(AppSettings.fromJson(stored).showTimer, isFalse);
  });
}
