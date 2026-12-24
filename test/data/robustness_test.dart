import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:sudoku/data/backup.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/daily_entry.dart';
import 'package:sudoku/data/models/day_activity.dart';
import 'package:sudoku/data/models/game_snapshot.dart';
import 'package:sudoku/data/models/json_read.dart';
import 'package:sudoku/data/models/stats.dart';
import 'package:sudoku/data/repositories/activity_repository.dart';
import 'package:sudoku/data/repositories/daily_repository.dart';
import 'package:sudoku/data/repositories/game_repository.dart';
import 'package:sudoku/data/repositories/settings_repository.dart';
import 'package:sudoku/data/repositories/stats_repository.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/generator.dart';
import 'package:sudoku/utils/achievements.dart';

import '../helpers.dart';

DailyEntry _daily(String key, {int seconds = 100, int mistakes = 0}) =>
    DailyEntry(
      dayKey: key,
      difficulty: Difficulty.easy,
      seconds: seconds,
      mistakes: mistakes,
      hintsUsed: 0,
    );

GameResult _win(DateTime at, {int seconds = 300}) => GameResult(
  difficulty: Difficulty.easy,
  seconds: seconds,
  mistakes: 0,
  hintsUsed: 0,
  won: true,
  finishedAt: at,
);

void main() {
  late Directory dir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
  });

  tearDown(() => closeTestHive(dir));

  void loadEverything() {
    SettingsRepository().load();
    StatsRepository().load();
    DailyRepository()
      ..load()
      ..streak(DateTime(2026, 5, 5))
      ..bestStreak();
    ActivityRepository()
      ..load()
      ..onThisDay(DateTime(2026, 5, 5))
      ..years();
    GameRepository().load();
  }

  test('a damaged backup can never stop the app from starting', () async {
    // Every value the app reads, replaced by every wrong type in turn.
    final fields = {
      'settings': ['settings', 'haptics', 'mistakeLimit', 'palette', 'locale'],
      'stats': ['easy', 'played', 'best'],
      'daily': ['2026-05-04', 'day', 'seconds', 'difficulty'],
      'activity': ['2026-05-04', 'games', 'daily', 'byDifficulty'],
      'game': ['current', 'givens', 'notes', 'selected'],
    };
    const junk = <Object?>[
      'x',
      1.5,
      -4,
      true,
      null,
      <Object?>[],
      {'a': 1},
    ];

    for (final value in junk) {
      final boxes = {
        for (final MapEntry(:key, value: names) in fields.entries)
          key: {
            names.first: {for (final name in names.skip(1)) name: value},
            'nonsense': value,
            '2026-99-99': {'games': 1},
          },
        'history': value,
      };
      final source = jsonEncode({'app': 'sudoku', 'format': 1, 'boxes': boxes});
      await BackupService().import(source);
      expect(loadEverything, returnsNormally, reason: 'every field = $value');

      // And the same one level up, where a whole record should be.
      final flat = jsonEncode({
        'app': 'sudoku',
        'format': 1,
        'boxes': {
          for (final MapEntry(:key, value: names) in fields.entries)
            key: {names.first: value, 'history': value},
        },
      });
      await BackupService().import(flat);
      expect(loadEverything, returnsNormally, reason: 'every record = $value');
    }
  });

  test('keys that Hive cannot frame are dropped on import', () async {
    final long = 'ă' * 200;
    await BackupService().import(
      jsonEncode({
        'app': 'sudoku',
        'format': 1,
        'boxes': {
          'settings': {
            long: 1,
            'settings': {'palette': 'riso'},
          },
        },
      }),
    );
    expect(HiveBoxes.box(HiveBoxes.settings).keys, ['settings']);

    // What matters is that the file on disk opens again.
    await Hive.close();
    Hive.init(dir.path);
    await Future.wait([
      for (final name in ['game', 'stats', 'daily', 'settings', 'activity'])
        Hive.openBox<dynamic>(name),
    ]);
    expect(SettingsRepository().load().paletteId, 'riso');
  });

  test('inspect survives boxes of the wrong shape', () {
    final report = BackupService().inspect(
      '{"app":"sudoku","format":1,"boxes":{"stats":[],"activity":{"a":{"games":"3"}}}}',
    );
    expect(report.status, BackupStatus.ok);
    expect(report.games, 0);
  });

  test('import removes what the file does not contain', () async {
    final service = BackupService();
    await DailyRepository().record(_daily('2026-05-04'));
    final backup = service.export();
    await DailyRepository().record(_daily('2026-05-05'));

    await service.import(backup);
    expect(DailyRepository().load().keys, ['2026-05-04']);
  });

  test('a saved game that cannot be won is not restored', () async {
    final good = GameSnapshot.fromPuzzle(
      Generator.generate(Difficulty.casual, seed: 1),
    ).toJson();
    expect(GameSnapshot.fromJson(good), isNotNull);

    final zeros = '0' * 81;
    expect(GameSnapshot.fromJson({...good, 'solution': zeros}), isNull);
    expect(GameSnapshot.fromJson({...good, 'values': zeros}), isNull);
    expect(GameSnapshot.fromJson({...good, 'selected': 500})!.selected, isNull);
  });

  test('day keys must be real days', () {
    expect(isDayKey('2028-02-29'), isTrue);
    expect(isDayKey('2026-02-29'), isFalse);
    expect(isDayKey('2026-13-01'), isFalse);
    expect(isDayKey('nonsense'), isFalse);
  });

  test(
    'a streak counts every day of the year, clock changes included',
    () async {
      final repo = DailyRepository();
      var day = DateTime.utc(2026);
      while (day.year == 2026) {
        await repo.record(_daily(DailyEntry.keyFor(day)));
        day = day.add(const Duration(days: 1));
      }
      // Only fails in a time zone that observes DST, which most players are in.
      expect(repo.streak(DateTime(2026, 12, 31)), 365);
      expect(repo.bestStreak(), 365);
    },
  );

  test('the best streak outlives the current one', () async {
    final repo = DailyRepository();
    for (var d = 1; d <= 7; d++) {
      await repo.record(_daily('2026-05-0$d'));
    }
    await repo.record(_daily('2026-06-01'));

    expect(repo.streak(DateTime(2026, 6, 10)), 0);
    expect(repo.bestStreak(), 7);
    final badges = computeAchievements(
      StatsRepository().load(),
      repo.bestStreak(),
    );
    expect(
      badges.singleWhere((a) => a.id == AchievementId.week).unlocked,
      isTrue,
    );
  });

  test('replaying a daily never makes its mark worse', () async {
    final repo = DailyRepository();
    await repo.record(_daily('2026-05-04', seconds: 200));
    await repo.record(_daily('2026-05-04', seconds: 50, mistakes: 2));
    expect(repo.load()['2026-05-04']!.flawless, isTrue);
    expect(repo.load()['2026-05-04']!.seconds, 200);

    await repo.record(_daily('2026-05-04', seconds: 90));
    expect(repo.load()['2026-05-04']!.seconds, 90);
  });

  test('the night badge survives the history limit', () async {
    final repo = StatsRepository();
    await repo.record(_win(DateTime(2026, 5, 4, 2)));
    for (var i = 0; i < StatsRepository.historyLimit; i++) {
      await repo.record(_win(DateTime(2026, 5, 4, 12)));
    }
    final badges = computeAchievements(repo.load(), 0);
    expect(
      badges.singleWhere((a) => a.id == AchievementId.night).unlocked,
      isTrue,
    );
  });

  test('fast hands means under three minutes, not exactly three', () async {
    bool unlocked() => computeAchievements(
      StatsRepository().load(),
      0,
    ).singleWhere((a) => a.id == AchievementId.speed).unlocked;

    await StatsRepository().record(_win(DateTime(2026, 5, 4), seconds: 180));
    expect(unlocked(), isFalse);
    await StatsRepository().record(_win(DateTime(2026, 5, 4), seconds: 179));
    expect(unlocked(), isTrue);
  });

  test('on this day never looks forward', () async {
    final repo = ActivityRepository();
    await repo.record(_win(DateTime(2024, 8, 31, 10)));
    await repo.record(_win(DateTime(2026, 8, 31, 10)));
    expect(
      repo.onThisDay(DateTime(2025, 8, 31)).map((DayActivity d) => d.dayKey),
      ['2024-08-31'],
    );
  });
}
