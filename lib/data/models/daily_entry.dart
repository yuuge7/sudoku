import '../../engine/difficulty.dart';
import 'json_read.dart';

/// One completed Daily Challenge, keyed by calendar day.
class DailyEntry {
  const DailyEntry({
    required this.dayKey,
    required this.difficulty,
    required this.seconds,
    required this.mistakes,
    required this.hintsUsed,
  });

  /// `yyyy-MM-dd` in local time — the day the player saw, not UTC.
  final String dayKey;

  final Difficulty difficulty;
  final int seconds;
  final int mistakes;
  final int hintsUsed;

  bool get flawless => mistakes == 0 && hintsUsed == 0;

  DateTime get date {
    final parts = dayKey.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  /// Whichever of two runs at the same day is the better one. Days stay
  /// replayable, and a sloppy replay must not wipe out a flawless mark.
  DailyEntry bestOf(DailyEntry other) {
    if (flawless != other.flawless) return flawless ? this : other;
    return other.seconds < seconds ? other : this;
  }

  Map<String, dynamic> toJson() => {
    'day': dayKey,
    'difficulty': difficulty.id,
    'seconds': seconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
  };

  static DailyEntry fromJson(Map<dynamic, dynamic> json) => DailyEntry(
    dayKey: readString(json['day']) ?? '',
    difficulty: Difficulty.fromId(readString(json['difficulty'])),
    seconds: readCount(json['seconds']),
    mistakes: readCount(json['mistakes']),
    hintsUsed: readCount(json['hints']),
  );

  static String keyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
