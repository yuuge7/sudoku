import 'logic_solver.dart';
import 'technique.dart';
import 'units.dart';

enum HintKind {
  /// A digit already on the board contradicts the solution.
  mistake,

  /// The next cell that can be worked out, with the reason why.
  placement,
}

class Hint {
  const Hint({
    required this.kind,
    required this.index,
    required this.technique,
    this.digit,
    this.steps = const [],
  });

  final HintKind kind;

  /// Cell the player should look at.
  final int index;

  /// Digit that belongs there. Null for a mistake hint — we point at the error
  /// rather than handing over the answer.
  final int? digit;

  /// Hardest technique among the [steps].
  final Technique technique;

  /// The reasoning, in order: whatever has to be ruled out first, then the
  /// placement itself. Every step is needed by a later one. Empty for a mistake
  /// and when no known technique applies.
  final List<LogicalStep> steps;
}

/// Turns the current board into advice.
///
/// Hints are deliberately the *easiest* available deduction, and they always
/// name the technique, so repeated use teaches the game instead of solving it.
class HintEngine {
  HintEngine._();

  /// [current] is the board as the player left it, [solution] the answer.
  static Hint? next(List<int> current, List<int> solution) {
    // A wrong digit poisons every deduction after it, so it comes first.
    for (var i = 0; i < Units.cells; i++) {
      final value = current[i];
      if (value != 0 && value != solution[i]) {
        return Hint(
          kind: HintKind.mistake,
          index: i,
          technique: Technique.nakedSingle,
        );
      }
    }

    final solver = LogicSolver(current);
    final ruledOut = <LogicalStep>[];

    // A step that only rules digits out is not advice on its own: a player who
    // is not tracking pencil marks cannot act on it. Walk on to the placement it
    // unlocks, and keep the steps to explain how we got there.
    for (var guard = 0; guard < 200; guard++) {
      final step = solver.nextStep();
      if (step == null) break;
      if (step.isPlacement) {
        final steps = _needed(current, [...ruledOut, step]);
        return Hint(
          kind: HintKind.placement,
          index: step.index!,
          digit: step.digit,
          technique: steps
              .map((s) => s.technique)
              .reduce((a, b) => a.rank >= b.rank ? a : b),
          steps: steps,
        );
      }
      ruledOut.add(step);
      solver.apply(step);
    }

    // Nothing logical left (only possible on a hand-entered grid): fall back to
    // the most constrained empty cell.
    var best = -1;
    var bestCount = 10;
    for (var i = 0; i < Units.cells; i++) {
      if (current[i] != 0) continue;
      final count = Units.countBits(solver.candidates[i]);
      if (count < bestCount) {
        bestCount = count;
        best = i;
      }
    }
    if (best == -1) return null;

    return Hint(
      kind: HintKind.placement,
      index: best,
      digit: solution[best],
      technique: Technique.guess,
    );
  }

  /// Drops every step the final placement does not depend on. The solver takes
  /// whatever it finds first, which is often in another corner of the board.
  static List<LogicalStep> _needed(List<int> board, List<LogicalStep> steps) {
    final kept = List<LogicalStep>.of(steps);
    // Backwards, so that dropping a step also frees the ones that fed it.
    for (var i = kept.length - 2; i >= 0; i--) {
      final without = List<LogicalStep>.of(kept)..removeAt(i);
      if (_follows(board, without)) kept.removeAt(i);
    }
    return kept;
  }

  /// Whether each step is justified by the ones before it.
  static bool _follows(List<int> board, List<LogicalStep> steps) {
    final solver = LogicSolver(board);
    for (final step in steps) {
      if (!solver.holds(step)) return false;
      solver.apply(step);
    }
    return true;
  }
}
