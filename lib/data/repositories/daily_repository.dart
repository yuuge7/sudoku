import '../hive_boxes.dart';
import '../models/daily_entry.dart';

/// Calendar of solved Daily Challenges, keyed by `yyyy-MM-dd`.
class DailyRepository {
  Map<String, DailyEntry> load() {
    final box = HiveBoxes.box(HiveBoxes.daily);
    final out = <String, DailyEntry>{};
    for (final key in box.keys) {
      final value = box.get(key);
      if (value is Map) out['$key'] = DailyEntry.fromJson(value);
    }
    return out;
  }

  DailyEntry? entryFor(DateTime date) {
    final value = HiveBoxes.box(HiveBoxes.daily).get(DailyEntry.keyFor(date));
    return value is Map ? DailyEntry.fromJson(value) : null;
  }

  Future<void> record(DailyEntry entry) =>
      HiveBoxes.box(HiveBoxes.daily).put(entry.dayKey, entry.toJson());

  /// Consecutive solved days ending today (or yesterday, so a streak does not
  /// die until the day is actually missed).
  int streak(DateTime today) {
    final solved = load().keys.toSet();
    var day = DateTime(today.year, today.month, today.day);
    if (!solved.contains(DailyEntry.keyFor(day))) {
      day = day.subtract(const Duration(days: 1));
      if (!solved.contains(DailyEntry.keyFor(day))) return 0;
    }
    var count = 0;
    while (solved.contains(DailyEntry.keyFor(day))) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  Future<void> reset() => HiveBoxes.box(HiveBoxes.daily).clear();
}
