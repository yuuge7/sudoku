import '../../engine/difficulty.dart';
import '../hive_boxes.dart';
import '../models/json_read.dart';
import '../models/stats.dart';

/// Per-difficulty aggregates plus a bounded history of finished games.
class StatsRepository {
  static const String _historyKey = 'history';

  /// Keeping the tail short means the stats screen never has to page.
  static const int historyLimit = 60;

  StatsSummary load() {
    final box = HiveBoxes.box(HiveBoxes.stats);
    final byDifficulty = <Difficulty, DifficultyStats>{};
    for (final difficulty in Difficulty.values) {
      byDifficulty[difficulty] = DifficultyStats.fromJson(
        readMap(box.get(difficulty.id)),
      );
    }
    final raw = _history(box.get(_historyKey));
    final recent = raw
        .whereType<Map<dynamic, dynamic>>()
        .map(GameResult.fromJson)
        .toList();
    return StatsSummary(byDifficulty: byDifficulty, recent: recent);
  }

  Future<StatsSummary> record(GameResult result) async {
    final box = HiveBoxes.box(HiveBoxes.stats);
    final current = DifficultyStats.fromJson(
      readMap(box.get(result.difficulty.id)),
    );
    final raw = _history(box.get(_historyKey));
    final history = [result.toJson(), ...raw].take(historyLimit).toList();
    // One batch, so the aggregate and the history always agree.
    await box.putAll({
      result.difficulty.id: current.merge(result).toJson(),
      _historyKey: history,
    });

    return load();
  }

  static List<dynamic> _history(Object? value) =>
      value is List ? value : const [];

  Future<void> reset() => HiveBoxes.box(HiveBoxes.stats).clear();
}
