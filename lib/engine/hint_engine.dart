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
    this.focus = const [],
    this.unitId,
    this.explanation = '',
  });

  final HintKind kind;

  /// Cell the player should look at.
  final int index;

  /// Digit that belongs there. Null for a mistake hint — we point at the error
  /// rather than handing over the answer.
  final int? digit;

  final Technique technique;
  final List<int> focus;
  final int? unitId;
  final String explanation;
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
          focus: [i],
          explanation: '${Units.nameOf(i)} cannot be $value.',
        );
      }
    }

    final solver = LogicSolver(current);
    var hardest = Technique.nakedSingle;

    // Walk past pure-elimination steps: a player who is not tracking pencil
    // marks cannot act on "remove 7 from R3C4", but the placement it unlocks is
    // still the right thing to point at.
    for (var guard = 0; guard < 200; guard++) {
      final step = solver.nextStep();
      if (step == null) break;
      if (step.technique.rank > hardest.rank) hardest = step.technique;
      if (step.isPlacement) {
        return Hint(
          kind: HintKind.placement,
          index: step.index!,
          digit: step.digit,
          technique: hardest.rank > step.technique.rank
              ? hardest
              : step.technique,
          focus: step.focus,
          unitId: step.unitId,
          explanation: step.explanation,
        );
      }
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
      focus: [best],
      explanation: '${Units.nameOf(best)} is ${solution[best]}.',
    );
  }
}
