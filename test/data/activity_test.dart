import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/models/day_activity.dart';
import 'package:sudoku/data/models/stats.dart';
import 'package:sudoku/data/repositories/activity_repository.dart';
import 'package:sudoku/engine/difficulty.dart';

import '../helpers.dart';

GameResult result(
  DateTime at, {
  bool won = true,
  int seconds = 120,
  int mistakes = 0,
  int hints = 0,
  bool daily = false,
  Difficulty difficulty = Difficulty.medium,
}) => GameResult(
  difficulty: difficulty,
  seconds: seconds,
  mistakes: mistakes,
  hintsUsed: hints,
  won: won,
  finishedAt: at,
  isDaily: daily,
);

void main() {
  late Directory dir;
  late ActivityRepository repo;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
    repo = ActivityRepository();
  });

  tearDown(() => closeTestHive(dir));

  test('games on the same day accumulate into one entry', () async {
    final day = DateTime(2026, 3, 14, 9);
    await repo.record(result(day, seconds: 200));
    await repo.record(result(day.add(const Duration(hours: 4)), seconds: 90));
    await repo.record(
      result(day.add(const Duration(hours: 6)), won: false, seconds: 45),
    );

    final entry = repo.forDay(day);
    expect(entry.games, 3);
    expect(entry.wins, 2);
    expect(entry.seconds, 335);
    expect(entry.bestSeconds, 90, reason: 'best is the fastest win');
    expect(entry.winsByDifficulty['medium'], 2);
  });

  test('a lost game never becomes the best time', () async {
    final day = DateTime(2026, 3, 15, 9);
    await repo.record(result(day, won: false, seconds: 10));
    expect(repo.forDay(day).bestSeconds, 0);
  });

  test('flawless and daily flags are sticky for the day', () async {
    final day = DateTime(2026, 3, 16, 9);
    await repo.record(result(day, daily: true));
    await repo.record(result(day, mistakes: 3, hints: 2));

    final entry = repo.forDay(day);
    expect(entry.dailyDone, isTrue);
    expect(entry.flawless, 1);
    expect(entry.mistakes, 3);
  });

  test('on this day finds the same date in earlier years only', () async {
    await repo.record(result(DateTime(2024, 8, 31, 10)));
    await repo.record(result(DateTime(2025, 8, 31, 10)));
    await repo.record(result(DateTime(2025, 8, 30, 10)));
    await repo.record(result(DateTime(2026, 8, 31, 10)));

    final matches = repo.onThisDay(DateTime(2026, 8, 31));
    expect(matches.map((d) => d.dayKey), ['2025-08-31', '2024-08-31']);
  });

  test('intensity grows with the number of games', () async {
    final day = DateTime(2026, 4, 1, 8);
    expect(const DayActivity(dayKey: 'x').intensity, 0);

    await repo.record(result(day));
    expect(repo.forDay(day).intensity, 1);
    await repo.record(result(day));
    expect(repo.forDay(day).intensity, 2);
    for (var i = 0; i < 4; i++) {
      await repo.record(result(day));
    }
    expect(repo.forDay(day).intensity, 4);
  });

  test('a solved daily alone still lights up the square', () {
    const entry = DayActivity(dayKey: '2026-01-01', dailyDone: true);
    expect(entry.isEmpty, isFalse);
    expect(entry.intensity, 1);
  });

  test('years lists every tracked year in order', () async {
    await repo.record(result(DateTime(2025, 2, 2)));
    await repo.record(result(DateTime(2024, 2, 2)));
    expect(repo.years(), [2024, 2025]);
  });

  test('a day key round-trips through parsing', () {
    final date = DateTime(2026, 12, 5);
    expect(DayActivity.parseKey(DayActivity.keyFor(date)), date);
  });
}
