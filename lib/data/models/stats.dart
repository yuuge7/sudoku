import '../../engine/difficulty.dart';
import 'json_read.dart';

/// Result of one finished game, win or loss.
class GameResult {
  const GameResult({
    required this.difficulty,
    required this.seconds,
    required this.mistakes,
    required this.hintsUsed,
    required this.won,
    required this.finishedAt,
    this.isDaily = false,
  });

  final Difficulty difficulty;
  final int seconds;
  final int mistakes;
  final int hintsUsed;
  final bool won;
  final DateTime finishedAt;
  final bool isDaily;

  /// No mistakes, no hints. The bar every achievement is measured against.
  bool get flawless => won && mistakes == 0 && hintsUsed == 0;

  /// Won between midnight and 4 AM.
  bool get isNightWin => won && finishedAt.hour < 4;

  Map<String, dynamic> toJson() => {
    'difficulty': difficulty.id,
    'seconds': seconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
    'won': won,
    'at': finishedAt.toIso8601String(),
    'daily': isDaily,
  };

  static GameResult fromJson(Map<dynamic, dynamic> json) => GameResult(
    difficulty: Difficulty.fromId(readString(json['difficulty'])),
    seconds: readCount(json['seconds']),
    mistakes: readCount(json['mistakes']),
    hintsUsed: readCount(json['hints']),
    won: readBool(json['won'], false),
    finishedAt:
        DateTime.tryParse(readString(json['at']) ?? '') ?? DateTime.now(),
    isDaily: readBool(json['daily'], false),
  );
}

/// Aggregate record for one difficulty tier.
class DifficultyStats {
  const DifficultyStats({
    this.played = 0,
    this.won = 0,
    this.bestSeconds = 0,
    this.totalSeconds = 0,
    this.flawless = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.nightWins = 0,
  });

  final int played;
  final int won;

  /// 0 means "no win yet".
  final int bestSeconds;

  /// Time spent on won games, used for the average.
  final int totalSeconds;

  final int flawless;
  final int currentStreak;
  final int bestStreak;

  /// Wins between midnight and 4 AM. Counted here because the game history is
  /// capped, so a badge read from it alone would be lost again later.
  final int nightWins;

  double get winRate => played == 0 ? 0 : won / played;
  int get averageSeconds => won == 0 ? 0 : totalSeconds ~/ won;
  bool get hasWins => won > 0;

  DifficultyStats merge(GameResult result) {
    final nextStreak = result.won ? currentStreak + 1 : 0;
    return DifficultyStats(
      played: played + 1,
      won: won + (result.won ? 1 : 0),
      bestSeconds:
          result.won && (bestSeconds == 0 || result.seconds < bestSeconds)
          ? result.seconds
          : bestSeconds,
      totalSeconds: totalSeconds + (result.won ? result.seconds : 0),
      flawless: flawless + (result.flawless ? 1 : 0),
      currentStreak: nextStreak,
      bestStreak: nextStreak > bestStreak ? nextStreak : bestStreak,
      nightWins: nightWins + (result.isNightWin ? 1 : 0),
    );
  }

  Map<String, dynamic> toJson() => {
    'played': played,
    'won': won,
    'best': bestSeconds,
    'total': totalSeconds,
    'flawless': flawless,
    'streak': currentStreak,
    'bestStreak': bestStreak,
    'night': nightWins,
  };

  static DifficultyStats fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const DifficultyStats();
    return DifficultyStats(
      played: readCount(json['played']),
      won: readCount(json['won']),
      bestSeconds: readCount(json['best']),
      totalSeconds: readCount(json['total']),
      flawless: readCount(json['flawless']),
      currentStreak: readCount(json['streak']),
      bestStreak: readCount(json['bestStreak']),
      nightWins: readCount(json['night']),
    );
  }
}

/// Whole-profile view built from the per-difficulty records.
class StatsSummary {
  const StatsSummary({required this.byDifficulty, required this.recent});

  final Map<Difficulty, DifficultyStats> byDifficulty;

  /// Newest first, capped by the repository.
  final List<GameResult> recent;

  static const empty = StatsSummary(byDifficulty: {}, recent: []);

  DifficultyStats operator [](Difficulty d) =>
      byDifficulty[d] ?? const DifficultyStats();

  int get totalPlayed =>
      byDifficulty.values.fold(0, (sum, s) => sum + s.played);
  int get totalWon => byDifficulty.values.fold(0, (sum, s) => sum + s.won);
  int get totalFlawless =>
      byDifficulty.values.fold(0, (sum, s) => sum + s.flawless);
  int get totalNightWins =>
      byDifficulty.values.fold(0, (sum, s) => sum + s.nightWins);
  int get totalSeconds =>
      byDifficulty.values.fold(0, (sum, s) => sum + s.totalSeconds);
  int get bestStreak => byDifficulty.values.fold(
    0,
    (best, s) => s.bestStreak > best ? s.bestStreak : best,
  );

  bool get isEmpty => totalPlayed == 0;
}
