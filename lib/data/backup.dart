import 'dart:convert';

import 'hive_boxes.dart';

/// Result of reading a backup file.
enum BackupStatus { ok, notJson, wrongApp, tooNew, empty }

class BackupReport {
  const BackupReport(this.status, {this.days = 0, this.games = 0});

  final BackupStatus status;

  /// Days of history the file carried, for the confirmation message.
  final int days;
  final int games;

  bool get isValid => status == BackupStatus.ok;
}

/// Whole-app export and import.
///
/// There is no account and no cloud, so this file *is* the migration path to a
/// new phone. It is plain JSON on purpose: readable, diffable, and repairable
/// by hand if it ever comes to that.
class BackupService {
  /// Bump when the shape changes in a way older builds cannot read. Older
  /// files stay importable; newer ones are refused rather than half-read.
  static const int formatVersion = 1;

  static const List<String> _boxes = [
    HiveBoxes.stats,
    HiveBoxes.daily,
    HiveBoxes.settings,
    HiveBoxes.activity,
    HiveBoxes.game,
  ];

  /// Everything the app knows, as pretty-printed JSON.
  String export({String? appVersion}) {
    final payload = <String, dynamic>{
      'app': 'sudoku',
      'format': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'appVersion': ?appVersion,
      'boxes': {
        for (final name in _boxes)
          name: {
            for (final key in HiveBoxes.box(name).keys)
              '$key': _sanitize(HiveBoxes.box(name).get(key)),
          },
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  String fileName({DateTime? now}) {
    final date = now ?? DateTime.now();
    final stamp =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return 'sudoku-backup-$stamp.json';
  }

  /// Checks a file without touching stored data, so the UI can describe what is
  /// about to be overwritten before the player commits.
  BackupReport inspect(String source) {
    final Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) {
        return const BackupReport(BackupStatus.notJson);
      }
      data = decoded;
    } on FormatException {
      return const BackupReport(BackupStatus.notJson);
    }

    if (data['app'] != 'sudoku') {
      return const BackupReport(BackupStatus.wrongApp);
    }
    final format = data['format'];
    if (format is! int || format > formatVersion) {
      return const BackupReport(BackupStatus.tooNew);
    }
    final boxes = data['boxes'];
    if (boxes is! Map) return const BackupReport(BackupStatus.notJson);

    final activity = boxes[HiveBoxes.activity];
    final days = activity is Map ? activity.length : 0;
    var games = 0;
    if (activity is Map) {
      for (final value in activity.values) {
        if (value is Map) games += value['games'] as int? ?? 0;
      }
    }
    if (days == 0 && (boxes[HiveBoxes.stats] as Map?)?.isEmpty != false) {
      return BackupReport(BackupStatus.empty, days: days, games: games);
    }
    return BackupReport(BackupStatus.ok, days: days, games: games);
  }

  /// Replaces stored data with the file's contents.
  ///
  /// Replace, not merge: merging two histories would have to invent a rule for
  /// every conflicting day, and silently guessing wrong with someone's records
  /// is worse than a clearly labelled overwrite.
  Future<BackupReport> import(String source) async {
    final report = inspect(source);
    if (!report.isValid && report.status != BackupStatus.empty) return report;

    final data = jsonDecode(source) as Map<String, dynamic>;
    final boxes = data['boxes'] as Map;

    for (final name in _boxes) {
      final box = HiveBoxes.box(name);
      final incoming = boxes[name];
      await box.clear();
      if (incoming is! Map) continue;
      for (final entry in incoming.entries) {
        await box.put('${entry.key}', entry.value);
      }
    }
    return report;
  }

  /// Hive hands back `Map<dynamic, dynamic>`, which `jsonEncode` refuses.
  static dynamic _sanitize(dynamic value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          '${entry.key}': _sanitize(entry.value),
      };
    }
    if (value is List) return value.map(_sanitize).toList();
    return value;
  }
}
