import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/backup.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/app_settings.dart';
import 'package:sudoku/data/models/stats.dart';
import 'package:sudoku/data/repositories/activity_repository.dart';
import 'package:sudoku/data/repositories/stats_repository.dart';
import 'package:sudoku/engine/difficulty.dart';

import '../helpers.dart';

void main() {
  late Directory dir;
  final service = BackupService();

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
  });

  tearDown(() => closeTestHive(dir));

  Future<void> seed() async {
    await HiveBoxes.box(HiveBoxes.settings)
        .put('settings', const AppSettings(paletteId: 'riso').toJson());
    await StatsRepository().record(
      GameResult(
        difficulty: Difficulty.hard,
        seconds: 300,
        mistakes: 1,
        hintsUsed: 0,
        won: true,
        finishedAt: DateTime(2026, 5, 4, 12),
      ),
    );
    await ActivityRepository().record(
      GameResult(
        difficulty: Difficulty.hard,
        seconds: 300,
        mistakes: 1,
        hintsUsed: 0,
        won: true,
        finishedAt: DateTime(2026, 5, 4, 12),
      ),
    );
  }

  test('export writes a labelled, parseable file', () async {
    await seed();
    final json = jsonDecode(service.export(appVersion: '1.2+3')) as Map;

    expect(json['app'], 'sudoku');
    expect(json['format'], BackupService.formatVersion);
    expect(json['appVersion'], '1.2+3');
    expect((json['boxes'] as Map).keys, containsAll(['stats', 'activity']));
  });

  test('a backup survives a full wipe', () async {
    await seed();
    final backup = service.export();

    await HiveBoxes.box(HiveBoxes.stats).clear();
    await HiveBoxes.box(HiveBoxes.activity).clear();
    await HiveBoxes.box(HiveBoxes.settings).clear();
    expect(StatsRepository().load().totalPlayed, 0);

    final report = await service.import(backup);

    expect(report.isValid, isTrue);
    expect(StatsRepository().load().totalWon, 1);
    expect(StatsRepository().load()[Difficulty.hard].bestSeconds, 300);
    expect(ActivityRepository().load()['2026-05-04']?.games, 1);
    expect(
      AppSettings.fromJson(
        HiveBoxes.box(HiveBoxes.settings).get('settings')
            as Map<dynamic, dynamic>,
      ).paletteId,
      'riso',
    );
  });

  test('import replaces rather than merges', () async {
    await seed();
    final backup = service.export();

    // A second game after the export must not survive the import.
    await StatsRepository().record(
      GameResult(
        difficulty: Difficulty.easy,
        seconds: 60,
        mistakes: 0,
        hintsUsed: 0,
        won: true,
        finishedAt: DateTime(2026, 6, 1),
      ),
    );
    expect(StatsRepository().load().totalWon, 2);

    await service.import(backup);
    expect(StatsRepository().load().totalWon, 1);
  });

  test('rubbish is rejected without touching stored data', () async {
    await seed();

    expect(service.inspect('not json at all').status, BackupStatus.notJson);
    expect(
      service.inspect('{"app":"chess","format":1,"boxes":{}}').status,
      BackupStatus.wrongApp,
    );
    expect(
      service.inspect('{"app":"sudoku","format":99,"boxes":{}}').status,
      BackupStatus.tooNew,
    );

    expect(StatsRepository().load().totalWon, 1);
  });

  test('the file name carries the date', () {
    expect(
      service.fileName(now: DateTime(2026, 1, 9)),
      'sudoku-backup-2026-01-09.json',
    );
  });
}
