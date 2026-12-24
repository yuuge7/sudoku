import 'dart:convert';

import 'hive_boxes.dart';
import 'models/json_read.dart';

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
        if (value is Map) games += readCount(value['games']);
      }
    }
    final stats = readMap(boxes[HiveBoxes.stats]) ?? const {};
    if (days == 0 && stats.isEmpty) {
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
      final incoming = {
        for (final entry in (readMap(boxes[name]) ?? const {}).entries)
          if (_isSafeKey('${entry.key}')) '${entry.key}': entry.value,
      };
      // Write first, then drop what the file does not have: being killed half
      // way through never leaves a box empty.
      await box.putAll(incoming);
      await box.deleteAll([
        for (final key in box.keys)
          if (!incoming.containsKey(key)) key,
      ]);
    }
    return report;
  }

  /// Every key the app writes is short plain ASCII. Hive stores a key's length
  /// in one byte, so a long one would corrupt the box it is written to.
  static bool _isSafeKey(String key) => _safeKey.hasMatch(key);

  static final RegExp _safeKey = RegExp(r'^[\x20-\x7E]{1,64}$');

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
