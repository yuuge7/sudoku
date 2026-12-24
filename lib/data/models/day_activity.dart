import '../../engine/difficulty.dart';
import 'json_read.dart';
import 'stats.dart';

/// One calendar day's play, kept forever.
///
/// [StatsRepository] only keeps the last 60 games, which is fine for a "recent
/// games" strip but useless for a year heatmap or for answering "what did I do
/// on this day last year". A day is a few dozen bytes, so 365 of them per year
/// costs nothing.
class DayActivity {
  const DayActivity({
    required this.dayKey,
    this.games = 0,
    this.wins = 0,
    this.seconds = 0,
    this.bestSeconds = 0,
    this.flawless = 0,
    this.hintsUsed = 0,
    this.mistakes = 0,
    this.dailyDone = false,
    this.winsByDifficulty = const {},
  });

  /// `yyyy-MM-dd`, local time — the day the player saw.
  final String dayKey;

  /// Games finished, won or lost.
  final int games;
  final int wins;

  /// Time spent on finished games.
  final int seconds;

  /// Fastest win of the day. 0 when there was none.
  final int bestSeconds;

  final int flawless;
  final int hintsUsed;
  final int mistakes;

  /// Whether the Daily Challenge was solved on this day.
  final bool dailyDone;

  final Map<String, int> winsByDifficulty;

  bool get isEmpty => games == 0 && !dailyDone;

  /// 0..4, used to pick a heatmap shade. Deliberately coarse: exact counts
  /// belong in the day detail, not in a 10px square.
  int get intensity {
    if (games == 0) return dailyDone ? 1 : 0;
    if (games >= 6) return 4;
    if (games >= 3) return 3;
    if (games >= 2) return 2;
    return 1;
  }

  DayActivity merge(GameResult result) {
    final byDifficulty = Map<String, int>.of(winsByDifficulty);
    if (result.won) {
      byDifficulty.update(
        result.difficulty.id,
        (v) => v + 1,
        ifAbsent: () => 1,
      );
    }
    return DayActivity(
      dayKey: dayKey,
      games: games + 1,
      wins: wins + (result.won ? 1 : 0),
      seconds: seconds + result.seconds,
      bestSeconds:
          result.won && (bestSeconds == 0 || result.seconds < bestSeconds)
          ? result.seconds
          : bestSeconds,
      flawless: flawless + (result.flawless ? 1 : 0),
      hintsUsed: hintsUsed + result.hintsUsed,
      mistakes: mistakes + result.mistakes,
      dailyDone: dailyDone || (result.won && result.isDaily),
      winsByDifficulty: byDifficulty,
    );
  }

  Difficulty? get topDifficulty {
    if (winsByDifficulty.isEmpty) return null;
    return Difficulty.values
        .where((d) => winsByDifficulty.containsKey(d.id))
        .fold<Difficulty?>(
          null,
          (best, d) => best == null || d.maxRank > best.maxRank ? d : best,
        );
  }

  Map<String, dynamic> toJson() => {
    'day': dayKey,
    'games': games,
    'wins': wins,
    'seconds': seconds,
    'best': bestSeconds,
    'flawless': flawless,
    'hints': hintsUsed,
    'mistakes': mistakes,
    'daily': dailyDone,
    'byDifficulty': winsByDifficulty,
  };

  static DayActivity fromJson(Map<dynamic, dynamic> json) => DayActivity(
    dayKey: readString(json['day']) ?? '',
    games: readCount(json['games']),
    wins: readCount(json['wins']),
    seconds: readCount(json['seconds']),
    bestSeconds: readCount(json['best']),
    flawless: readCount(json['flawless']),
    hintsUsed: readCount(json['hints']),
    mistakes: readCount(json['mistakes']),
    dailyDone: readBool(json['daily'], false),
    winsByDifficulty: {
      for (final entry in (readMap(json['byDifficulty']) ?? const {}).entries)
        '${entry.key}': readCount(entry.value),
    },
  );

  static String keyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// The same calendar day in earlier years, newest first, skipping days with
  /// nothing on them.
  static List<DayActivity> onThisDay(
    Iterable<DayActivity> days,
    DateTime date,
  ) {
    return days.where((day) {
      if (day.isEmpty) return false;
      final parsed = parseKey(day.dayKey);
      return parsed.month == date.month &&
          parsed.day == date.day &&
          parsed.year < date.year;
    }).toList()..sort((a, b) => b.dayKey.compareTo(a.dayKey));
  }

  static DateTime parseKey(String key) {
    final parts = key.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }
}
