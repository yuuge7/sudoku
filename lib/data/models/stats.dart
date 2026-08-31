import '../../engine/difficulty.dart';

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
    difficulty: Difficulty.fromId(json['difficulty'] as String?),
    seconds: json['seconds'] as int? ?? 0,
    mistakes: json['mistakes'] as int? ?? 0,
    hintsUsed: json['hints'] as int? ?? 0,
    won: json['won'] as bool? ?? false,
    finishedAt:
        DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
    isDaily: json['daily'] as bool? ?? false,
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
  };

  static DifficultyStats fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const DifficultyStats();
    return DifficultyStats(
      played: json['played'] as int? ?? 0,
      won: json['won'] as int? ?? 0,
      bestSeconds: json['best'] as int? ?? 0,
      totalSeconds: json['total'] as int? ?? 0,
      flawless: json['flawless'] as int? ?? 0,
      currentStreak: json['streak'] as int? ?? 0,
      bestStreak: json['bestStreak'] as int? ?? 0,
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
  int get totalSeconds =>
      byDifficulty.values.fold(0, (sum, s) => sum + s.totalSeconds);
  int get bestStreak => byDifficulty.values.fold(
    0,
    (best, s) => s.bestStreak > best ? s.bestStreak : best,
  );

  bool get isEmpty => totalPlayed == 0;
}
