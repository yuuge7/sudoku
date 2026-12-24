import '../hive_boxes.dart';
import '../models/day_activity.dart';
import '../models/json_read.dart';
import '../models/stats.dart';

/// Per-day play history, kept for as long as the app is installed.
class ActivityRepository {
  Map<String, DayActivity> load() {
    final box = HiveBoxes.box(HiveBoxes.activity);
    final out = <String, DayActivity>{};
    for (final key in box.keys) {
      final value = box.get(key);
      // The box key is the authority on which day this is; screens parse it.
      if (value is! Map || !isDayKey('$key')) continue;
      out['$key'] = DayActivity.fromJson({...value, 'day': '$key'});
    }
    return out;
  }

  DayActivity forDay(DateTime date) {
    final key = DayActivity.keyFor(date);
    final value = HiveBoxes.box(HiveBoxes.activity).get(key);
    return value is Map
        ? DayActivity.fromJson(value)
        : DayActivity(dayKey: key);
  }

  Future<void> record(GameResult result) {
    final key = DayActivity.keyFor(result.finishedAt);
    final box = HiveBoxes.box(HiveBoxes.activity);
    final existing = box.get(key);
    final current = existing is Map
        ? DayActivity.fromJson(existing)
        : DayActivity(dayKey: key);
    return box.put(key, current.merge(result).toJson());
  }

  /// The same calendar day in earlier years, newest first. This is what powers
  /// the "on this day" panel.
  List<DayActivity> onThisDay(DateTime date) {
    return DayActivity.onThisDay(load().values, date);
  }

  /// Years that have at least one recorded day, ascending.
  List<int> years() {
    final years =
        load().keys
            .where((k) => k.length >= 4)
            .map((k) => int.tryParse(k.substring(0, 4)))
            .whereType<int>()
            .toSet()
            .toList()
          ..sort();
    return years;
  }

  Future<void> reset() => HiveBoxes.box(HiveBoxes.activity).clear();
}
