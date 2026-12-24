import 'units.dart';

/// Solving techniques a human would use, ordered by how hard they are to spot.
///
/// [rank] drives both difficulty rating and the order [LogicSolver] tries them
/// in, so a hint is always the easiest move available rather than the cleverest.
enum Technique {
  nakedSingle(0, 'Naked single'),
  hiddenSingle(1, 'Hidden single'),
  lockedCandidates(2, 'Locked candidates'),
  nakedPair(3, 'Naked pair'),
  hiddenPair(4, 'Hidden pair'),
  nakedTriple(5, 'Naked triple'),
  xWing(6, 'X-Wing'),
  guess(7, 'Trial and error');

  const Technique(this.rank, this.label);

  final int rank;
  final String label;
}

/// One move produced by [LogicSolver]: either a digit placement or a set of
/// candidate eliminations that unblock the next placement.
class LogicalStep {
  const LogicalStep({
    required this.technique,
    required this.explanation,
    this.index,
    this.digit,
    this.eliminations = const [],
    this.focus = const [],
    this.units = const [],
    this.digits = const [],
  });

  final Technique technique;

  /// Target cell when this step places a digit.
  final int? index;

  /// Digit being placed, or the digit an elimination is about.
  final int? digit;

  /// `(cellIndex, digit)` pairs removed from the candidate grid.
  final List<(int, int)> eliminations;

  /// Cells worth highlighting to explain the step.
  final List<int> focus;

  /// Units the reasoning happened in, as indices into [Units.all]. The ones it
  /// starts from come first: a locked candidate lists where the digit is
  /// confined and then where that rules it out, an X-Wing lists its two base
  /// lines and then the two lines it clears.
  final List<int> units;

  /// The digits a pair or triple is made of. Empty for everything else.
  final List<int> digits;

  /// English sentence for tests and debugging. The UI builds its own localized
  /// copy from the fields above.
  final String explanation;

  bool get isPlacement =>
      index != null && digit != null && eliminations.isEmpty;

  @override
  String toString() => '${technique.label}: $explanation';
}

/// Convenience for building explanations without importing [Units] everywhere.
String cellName(int index) => Units.nameOf(index);
