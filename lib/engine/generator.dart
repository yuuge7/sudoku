import 'dart:math';

import 'difficulty.dart';
import 'logic_solver.dart';
import 'solver.dart';
import 'technique.dart';
import 'units.dart';

/// A generated puzzle plus everything the game needs to score it.
class Puzzle {
  const Puzzle({
    required this.givens,
    required this.solution,
    required this.difficulty,
    required this.seed,
    required this.hardest,
  });

  /// Starting grid; `0` marks a cell the player fills in.
  final List<int> givens;

  /// The one and only answer.
  final List<int> solution;

  final Difficulty difficulty;

  /// Reproduces this exact puzzle when fed back to [Generator.generate].
  final int seed;

  /// Hardest technique needed to finish it logically.
  final Technique hardest;

  int get clueCount => givens.where((v) => v != 0).length;
}

/// Builds puzzles that are guaranteed unique *and* guaranteed solvable without
/// guessing.
///
/// The loop is: make a full grid, then remove clues one at a time, rejecting
/// any removal that either creates a second solution or pushes the puzzle past
/// the requested difficulty ceiling.
class Generator {
  Generator._();

  /// A complete, valid, randomly ordered solution grid.
  static List<int> fullGrid(Random rng) {
    final solved = Solver.solve(List<int>.filled(Units.cells, 0), random: rng);
    // The empty grid always solves; the bang is safe and keeps callers clean.
    return solved!;
  }

  /// Deterministic for a given [seed]: the same seed always yields the same
  /// puzzle, which is what makes the Daily Challenge identical on every device.
  static Puzzle generate(Difficulty difficulty, {int? seed, int? maxAttempts}) {
    final resolvedSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final rng = Random(resolvedSeed);
    final attempts = maxAttempts ?? difficulty.attempts;

    Puzzle? best;
    var bestScore = -1;

    for (var attempt = 0; attempt < attempts; attempt++) {
      final solution = fullGrid(rng);
      final working = List<int>.of(solution);

      final order = List<int>.generate(Units.cells, (i) => i)..shuffle(rng);
      var clues = Units.cells;

      for (final index in order) {
        if (clues <= difficulty.minClues) break;
        if (working[index] == 0) continue;

        // Symmetric digging removes the 180-degree twin as well, which is what
        // gives easier grids their newspaper look.
        final twin = Units.cells - 1 - index;
        final removing = difficulty.symmetric && twin != index
            ? <int>[index, twin]
            : <int>[index];
        if (removing.any((i) => working[i] == 0)) continue;
        if (clues - removing.length < difficulty.minClues) continue;

        final backup = {for (final i in removing) i: working[i]};
        for (final i in removing) {
          working[i] = 0;
        }

        final stillFine =
            Solver.hasUniqueSolution(working) &&
            LogicSolver(working).run().hardest.rank <= difficulty.maxRank;

        if (stillFine) {
          clues -= removing.length;
        } else {
          backup.forEach((i, value) => working[i] = value);
        }
      }

      final report = LogicSolver(working).run();
      final candidate = Puzzle(
        givens: List<int>.unmodifiable(working),
        solution: List<int>.unmodifiable(solution),
        difficulty: difficulty,
        seed: resolvedSeed,
        hardest: report.hardest,
      );

      if (difficulty.accepts(report)) return candidate;

      // Keep the toughest near miss, so an unlucky seed still returns the most
      // on-target puzzle we saw rather than the first one.
      if (best == null || (report.solved && report.score > bestScore)) {
        bestScore = report.solved ? report.score : bestScore;
        best = candidate;
      }
    }

    return best!;
  }

  /// The puzzle for a calendar day. Difficulty ramps across the week, so Monday
  /// is a coffee break and Sunday is a fight.
  static Puzzle daily(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final seed = day.year * 10000 + day.month * 100 + day.day;
    return generate(dailyDifficulty(day), seed: seed);
  }

  /// Difficulty of the Daily Challenge for a given day.
  ///
  /// Deliberately capped at [Difficulty.medium]. The daily is a streak
  /// mechanic, and a streak is only motivating while it is reachable — a
  /// beginner losing a fortnight's run to one vicious Sunday grid is the
  /// fastest way to make them stop opening the app. The week peaks midweek and
  /// eases off again for the weekend, when people play casually.
  static Difficulty dailyDifficulty(DateTime date) {
    const week = [
      Difficulty.easy, // Monday
      Difficulty.easy, // Tuesday
      Difficulty.medium, // Wednesday
      Difficulty.medium, // Thursday
      Difficulty.medium, // Friday
      Difficulty.easy, // Saturday
      Difficulty.easy, // Sunday
    ];
    return week[date.weekday - 1];
  }

  /// Wraps a hand-entered grid as a [Puzzle], or returns `null` when it is not
  /// a legal, uniquely solvable Sudoku. Used by the custom-puzzle screen.
  static Puzzle? fromGivens(List<int> givens, {int? seed}) {
    if (givens.length != Units.cells) return null;
    if (!Solver.isConsistent(givens)) return null;
    if (!Solver.hasUniqueSolution(givens)) return null;
    final solution = Solver.solve(givens);
    if (solution == null) return null;
    final report = LogicSolver(givens).run();
    return Puzzle(
      givens: List<int>.unmodifiable(givens),
      solution: List<int>.unmodifiable(solution),
      difficulty: Difficulty.rate(report),
      seed: seed ?? 0,
      hardest: report.hardest,
    );
  }
}
