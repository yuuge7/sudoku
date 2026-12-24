import 'dart:math';

import '../hive_boxes.dart';
import '../models/daily_entry.dart';
import '../models/day_activity.dart';
import '../models/json_read.dart';

/// Calendar of solved Daily Challenges, keyed by `yyyy-MM-dd`.
class DailyRepository {
  Map<String, DailyEntry> load() {
    final box = HiveBoxes.box(HiveBoxes.daily);
    final out = <String, DailyEntry>{};
    for (final key in box.keys) {
      final value = box.get(key);
      if (value is! Map || !isDayKey('$key')) continue;
      out['$key'] = DailyEntry.fromJson({...value, 'day': '$key'});
    }
    return out;
  }

  DailyEntry? entryFor(DateTime date) {
    final value = HiveBoxes.box(HiveBoxes.daily).get(DailyEntry.keyFor(date));
    return value is Map ? DailyEntry.fromJson(value) : null;
  }

  Future<void> record(DailyEntry entry) {
    final box = HiveBoxes.box(HiveBoxes.daily);
    final existing = box.get(entry.dayKey);
    final best = existing is Map
        ? DailyEntry.fromJson(existing).bestOf(entry)
        : entry;
    return box.put(entry.dayKey, best.toJson());
  }

  /// Consecutive solved days ending today (or yesterday, so a streak does not
  /// die until the day is actually missed).
  int streak(DateTime today) {
    final solved = load().keys.toSet();
    final day = DateTime.utc(today.year, today.month, today.day);
    final current = _runEndingOn(day, solved);
    return current > 0 ? current : _runEndingOn(_dayBefore(day), solved);
  }

  /// The longest streak ever, which is what the badge is measured against.
  int bestStreak() {
    final solved = load().keys.toSet();
    var best = 0;
    for (final key in solved) {
      final date = DayActivity.parseKey(key);
      final day = DateTime.utc(date.year, date.month, date.day);
      // Only count from the last day of each run.
      final next = DateTime.utc(day.year, day.month, day.day + 1);
      if (solved.contains(DailyEntry.keyFor(next))) continue;
      best = max(best, _runEndingOn(day, solved));
    }
    return best;
  }

  static int _runEndingOn(DateTime day, Set<String> solved) {
    var count = 0;
    var cursor = day;
    while (solved.contains(DailyEntry.keyFor(cursor))) {
      count++;
      cursor = _dayBefore(cursor);
    }
    return count;
  }

  /// Calendar arithmetic in UTC. Taking 24 hours off a local midnight skips a
  /// whole day when the clocks go forward.
  static DateTime _dayBefore(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day - 1);

  Future<void> reset() => HiveBoxes.box(HiveBoxes.daily).clear();
}
