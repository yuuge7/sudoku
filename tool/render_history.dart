// Renders the History screen with two years of synthetic play and writes the
// image to docs/screenshots. Run with:
//   flutter test --update-goldens tool/render_history.dart
//
// It lives in tool/ so a normal `flutter test` never runs it: it is a preview
// generator, not an assertion about pixels.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/day_activity.dart';
import 'package:sudoku/data/models/stats.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/screens/history/history_screen.dart';

import '../test/helpers.dart';

void main() {
  late Directory dir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
  });

  tearDown(() => closeTestHive(dir));

  testWidgets('history preview', (tester) async {
    final rng = Random(7);
    final end = DateTime(2026, 8, 31);

    // Two years of uneven play, so the heatmap shows real texture. Built in
    // memory and written once: hundreds of awaited Hive writes never settle
    // inside a widget test's fake-clock zone.
    final seeded = <String, dynamic>{};
    for (var back = 0; back < 730; back++) {
      final day = end.subtract(Duration(days: back));
      if (rng.nextDouble() < 0.45) continue;
      final games = 1 + rng.nextInt(5);
      var entry = DayActivity(dayKey: DayActivity.keyFor(day));
      for (var i = 0; i < games; i++) {
        entry = entry.merge(
          GameResult(
            difficulty:
                Difficulty.values[rng.nextInt(Difficulty.values.length)],
            seconds: 90 + rng.nextInt(900),
            mistakes: rng.nextInt(3),
            hintsUsed: rng.nextInt(2),
            won: rng.nextDouble() > 0.2,
            finishedAt: DateTime(day.year, day.month, day.day, 10 + i),
            isDaily: i == 0 && rng.nextDouble() > 0.4,
          ),
        );
      }
      seeded[entry.dayKey] = entry.toJson();
    }
    await tester.runAsync(
      () => HiveBoxes.box(HiveBoxes.activity).putAll(seeded),
    );

    await tester.binding.setSurfaceSize(const Size(460, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      wrapForTest(HistoryScreen(initialDate: DateTime(2026, 8, 31))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await expectLater(
      find.byType(HistoryScreen),
      matchesGoldenFile('../build/history-render.png'),
    );
  });
}
