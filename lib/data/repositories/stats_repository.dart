import '../../engine/difficulty.dart';
import '../hive_boxes.dart';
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
        box.get(difficulty.id) as Map<dynamic, dynamic>?,
      );
    }
    final raw = (box.get(_historyKey) as List<dynamic>?) ?? const [];
    final recent = raw
        .whereType<Map<dynamic, dynamic>>()
        .map(GameResult.fromJson)
        .toList();
    return StatsSummary(byDifficulty: byDifficulty, recent: recent);
  }

  Future<StatsSummary> record(GameResult result) async {
    final box = HiveBoxes.box(HiveBoxes.stats);
    final current = DifficultyStats.fromJson(
      box.get(result.difficulty.id) as Map<dynamic, dynamic>?,
    );
    await box.put(result.difficulty.id, current.merge(result).toJson());

    final raw = (box.get(_historyKey) as List<dynamic>?) ?? const [];
    final history = [result.toJson(), ...raw].take(historyLimit).toList();
    await box.put(_historyKey, history);

    return load();
  }

  Future<void> reset() => HiveBoxes.box(HiveBoxes.stats).clear();
}
