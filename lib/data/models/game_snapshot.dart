import '../../engine/difficulty.dart';
import '../../engine/generator.dart';
import '../../engine/units.dart';

/// Everything needed to put a half-finished game back on screen.
///
/// Stored as plain JSON rather than a generated Hive adapter: the shape is
/// small, and a hand-written codec means no build_runner step for contributors
/// and no risk of an adapter mismatch corrupting a saved game after a refactor.
class GameSnapshot {
  GameSnapshot({
    required this.givens,
    required this.solution,
    required this.values,
    required this.notes,
    required this.difficulty,
    required this.seed,
    required this.elapsedSeconds,
    required this.mistakes,
    required this.hintsUsed,
    required this.startedAt,
    this.selected,
    this.dailyKey,
    this.isCustom = false,
  });

  factory GameSnapshot.fromPuzzle(
    Puzzle puzzle, {
    String? dailyKey,
    bool isCustom = false,
  }) {
    return GameSnapshot(
      givens: List<int>.of(puzzle.givens),
      solution: List<int>.of(puzzle.solution),
      values: List<int>.of(puzzle.givens),
      notes: List<int>.filled(Units.cells, 0),
      difficulty: puzzle.difficulty,
      seed: puzzle.seed,
      elapsedSeconds: 0,
      mistakes: 0,
      hintsUsed: 0,
      startedAt: DateTime.now(),
      dailyKey: dailyKey,
      isCustom: isCustom,
    );
  }

  /// Starting clues; `0` where the player must fill in.
  final List<int> givens;
  final List<int> solution;

  /// Current board, givens included.
  final List<int> values;

  /// Pencil marks per cell, as digit bitmasks.
  final List<int> notes;

  final Difficulty difficulty;
  final int seed;
  final int elapsedSeconds;
  final int mistakes;
  final int hintsUsed;
  final DateTime startedAt;

  /// Cell under the cursor, kept so resuming lands where you left off.
  final int? selected;

  /// `yyyy-MM-dd` when this is the Daily Challenge.
  final String? dailyKey;

  /// Hand-entered grids do not count towards stats.
  final bool isCustom;

  bool get isDaily => dailyKey != null;

  bool isGiven(int index) => givens[index] != 0;

  bool get isSolved {
    for (var i = 0; i < Units.cells; i++) {
      if (values[i] != solution[i]) return false;
    }
    return true;
  }

  int get filledCount => values.where((v) => v != 0).length;

  double get progress =>
      (filledCount - givens.where((v) => v != 0).length) /
      (Units.cells - givens.where((v) => v != 0).length).clamp(1, Units.cells);

  /// How many of [digit] are still missing from the board.
  int remainingFor(int digit) =>
      Units.side - values.where((v) => v == digit).length;

  GameSnapshot copyWith({
    List<int>? values,
    List<int>? notes,
    int? elapsedSeconds,
    int? mistakes,
    int? hintsUsed,
    int? selected,
    bool clearSelection = false,
  }) {
    return GameSnapshot(
      givens: givens,
      solution: solution,
      values: values ?? this.values,
      notes: notes ?? this.notes,
      difficulty: difficulty,
      seed: seed,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      mistakes: mistakes ?? this.mistakes,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      startedAt: startedAt,
      selected: clearSelection ? null : (selected ?? this.selected),
      dailyKey: dailyKey,
      isCustom: isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
    'givens': givens.join(),
    'solution': solution.join(),
    'values': values.join(),
    'notes': notes,
    'difficulty': difficulty.id,
    'seed': seed,
    'elapsed': elapsedSeconds,
    'mistakes': mistakes,
    'hints': hintsUsed,
    'startedAt': startedAt.toIso8601String(),
    'selected': selected,
    'dailyKey': dailyKey,
    'custom': isCustom,
  };

  static GameSnapshot? fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return null;
    try {
      final givens = _digits(json['givens'] as String);
      final solution = _digits(json['solution'] as String);
      final values = _digits(json['values'] as String);
      if (givens.length != Units.cells ||
          solution.length != Units.cells ||
          values.length != Units.cells) {
        return null;
      }
      return GameSnapshot(
        givens: givens,
        solution: solution,
        values: values,
        notes:
            List<int>.from(json['notes'] as List? ?? const []).length ==
                Units.cells
            ? List<int>.from(json['notes'] as List)
            : List<int>.filled(Units.cells, 0),
        difficulty: Difficulty.fromId(json['difficulty'] as String?),
        seed: json['seed'] as int? ?? 0,
        elapsedSeconds: json['elapsed'] as int? ?? 0,
        mistakes: json['mistakes'] as int? ?? 0,
        hintsUsed: json['hints'] as int? ?? 0,
        startedAt:
            DateTime.tryParse(json['startedAt'] as String? ?? '') ??
            DateTime.now(),
        selected: json['selected'] as int?,
        dailyKey: json['dailyKey'] as String?,
        isCustom: json['custom'] as bool? ?? false,
      );
    } catch (_) {
      // A snapshot we cannot read is a snapshot we throw away; the player gets
      // a fresh board instead of a crash loop.
      return null;
    }
  }

  static List<int> _digits(String source) =>
      source.split('').map((c) => int.tryParse(c) ?? 0).toList();
}

/// One reversible action, so undo can put back both the digit and the notes it
/// wiped out.
class Move {
  const Move({
    required this.index,
    required this.beforeValue,
    required this.afterValue,
    required this.beforeNotes,
    required this.afterNotes,
    this.clearedNotes = const {},
  }) : bulkBefore = null,
       bulkAfter = null;

  /// A move that rewrites many cells' notes at once — filling every candidate,
  /// for instance. Kept as one undo step so a single tap is a single undo.
  const Move.bulk({required Map<int, int> before, required Map<int, int> after})
    : index = -1,
      beforeValue = 0,
      afterValue = 0,
      beforeNotes = 0,
      afterNotes = 0,
      clearedNotes = const {},
      bulkBefore = before,
      bulkAfter = after;

  final int index;
  final int beforeValue;
  final int afterValue;
  final int beforeNotes;
  final int afterNotes;

  /// Peer cells whose notes were auto-cleaned, and what they held.
  final Map<int, int> clearedNotes;

  /// Notes before and after a bulk rewrite, keyed by cell.
  final Map<int, int>? bulkBefore;
  final Map<int, int>? bulkAfter;

  bool get isBulk => bulkBefore != null;
}
