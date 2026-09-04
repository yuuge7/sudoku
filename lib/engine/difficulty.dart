import 'logic_solver.dart';
import 'technique.dart';

/// The five difficulty tiers.
///
/// A tier is defined by the techniques a puzzle *requires* — clue count alone
/// lies, since 30 clues can be trivial or vicious. Clue floors are still used
/// to keep the easy tiers looking like a newspaper grid rather than a sparse
/// expert one.
///
/// The ladder is deliberately gentle. A tier that takes half an hour is a tier
/// most people close the app in the middle of, so each step up adds exactly one
/// new technique and roughly six fewer clues: Casual is naked singles only,
/// Easy adds hidden singles, Medium adds locked candidates, Hard adds pairs,
/// and only Brutal reaches triples and X-Wings. [rate] must stay in step with
/// the [maxRank] of each tier.
///
/// [maxRank] never reaches [Technique.guess], so every puzzle the app ships is
/// solvable by pure logic. That is what lets the hint engine always have an
/// answer, and it is why a player is never asked to guess.
enum Difficulty {
  casual(
    minRank: 0,
    maxRank: 0,
    minClues: 46,
    minScore: 0,
    hints: 5,
    attempts: 12,
    symmetric: true,
  ),
  easy(
    minRank: 0,
    maxRank: 1,
    minClues: 38,
    minScore: 0,
    hints: 5,
    attempts: 16,
    symmetric: true,
  ),
  medium(
    minRank: 1,
    maxRank: 2,
    minClues: 32,
    minScore: 50,
    hints: 5,
    attempts: 40,
    symmetric: true,
  ),
  hard(
    minRank: 2,
    maxRank: 4,
    minClues: 28,
    minScore: 100,
    hints: 4,
    attempts: 60,
    symmetric: true,
  ),
  brutal(
    minRank: 3,
    maxRank: 6,
    minClues: 24,
    minScore: 140,
    hints: 3,
    attempts: 120,
    symmetric: false,
  );

  const Difficulty({
    required this.minRank,
    required this.maxRank,
    required this.minClues,
    required this.minScore,
    required this.hints,
    required this.attempts,
    required this.symmetric,
  });

  /// Hardest technique the puzzle must need, so an easy grid never sneaks into
  /// the Brutal slot.
  final int minRank;

  /// Hardest technique the puzzle may need.
  final int maxRank;

  /// Digging stops here. `17` means "dig as deep as uniqueness allows" — that
  /// is the proven minimum clue count for a unique Sudoku.
  final int minClues;

  /// Weighted [SolveReport.score] floor, which separates tiers that share a
  /// technique ceiling.
  final int minScore;

  /// Hints granted per game.
  final int hints;

  /// How many full grids to try before settling for the best near miss.
  /// Harder tiers are rarer, so they get more shots.
  final int attempts;

  /// Whether clues are removed in 180-degree-rotational pairs. Pretty, but it
  /// caps how far you can dig — so the two hardest tiers dig freely.
  final bool symmetric;

  /// Persisted as a string so reordering the enum never corrupts saved data.
  String get id => name;

  static Difficulty fromId(String? id) => Difficulty.values.firstWhere(
    (d) => d.name == id,
    orElse: () => Difficulty.easy,
  );

  /// Where a solved report lands on this scale.
  static Difficulty rate(SolveReport report) {
    if (!report.solved) return Difficulty.brutal;
    return switch (report.hardest.rank) {
      0 => Difficulty.casual,
      1 => Difficulty.easy,
      2 => Difficulty.medium,
      3 || 4 => Difficulty.hard,
      _ => Difficulty.brutal,
    };
  }

  bool accepts(SolveReport report) =>
      report.solved &&
      report.hardest.rank >= minRank &&
      report.hardest.rank <= maxRank &&
      report.score >= minScore;
}
