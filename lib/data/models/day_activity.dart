import '../../engine/difficulty.dart';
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
    dayKey: json['day'] as String? ?? '',
    games: json['games'] as int? ?? 0,
    wins: json['wins'] as int? ?? 0,
    seconds: json['seconds'] as int? ?? 0,
    bestSeconds: json['best'] as int? ?? 0,
    flawless: json['flawless'] as int? ?? 0,
    hintsUsed: json['hints'] as int? ?? 0,
    mistakes: json['mistakes'] as int? ?? 0,
    dailyDone: json['daily'] as bool? ?? false,
    winsByDifficulty: {
      for (final entry in (json['byDifficulty'] as Map? ?? const {}).entries)
        '${entry.key}': entry.value as int? ?? 0,
    },
  );

  static String keyFor(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime parseKey(String key) {
    final parts = key.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }
}
