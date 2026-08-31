import '../../engine/difficulty.dart';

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

  Map<String, dynamic> toJson() => {
    'day': dayKey,
    'difficulty': difficulty.id,
    'seconds': seconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
  };

  static DailyEntry fromJson(Map<dynamic, dynamic> json) => DailyEntry(
    dayKey: json['day'] as String? ?? '',
    difficulty: Difficulty.fromId(json['difficulty'] as String?),
    seconds: json['seconds'] as int? ?? 0,
    mistakes: json['mistakes'] as int? ?? 0,
    hintsUsed: json['hints'] as int? ?? 0,
  );

  static String keyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
