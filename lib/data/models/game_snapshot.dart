import '../../engine/difficulty.dart';
import '../../engine/generator.dart';
import '../../engine/solver.dart';
import '../../engine/units.dart';
import 'json_read.dart';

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
    this.silentMistakes = 0,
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

  /// Mistakes the player was told about. This is what the limit is held against.
  final int mistakes;

  /// Mistakes made while the limit was off, when nothing pointed them out. They
  /// keep a run from being scored as flawless but can never lose the game.
  final int silentMistakes;

  int get totalMistakes => mistakes + silentMistakes;

  final int hintsUsed;
  final DateTime startedAt;

  /// Cell under the cursor, kept so resuming lands where you left off.
  final int? selected;

  /// `yyyy-MM-dd` when this is the Daily Challenge.
  final String? dailyKey;

  /// Hand-entered grids do not count towards stats.
  final bool isCustom;

  bool get isDaily => dailyKey != null;

  /// Whether throwing this game away would lose anything the player did.
  bool get isStarted =>
      totalMistakes > 0 ||
      hintsUsed > 0 ||
      notes.any((mask) => mask != 0) ||
      progress > 0;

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
    int? silentMistakes,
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
      silentMistakes: silentMistakes ?? this.silentMistakes,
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
    'silentMistakes': silentMistakes,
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
      if (!_isPlayable(givens, solution, values)) return null;

      final notes = json['notes'];
      final selected = json['selected'];
      final dailyKey = readString(json['dailyKey']);
      return GameSnapshot(
        givens: givens,
        solution: solution,
        values: values,
        notes: notes is List && notes.length == Units.cells
            ? [for (final mask in notes) readInt(mask) & Units.allDigits]
            : List<int>.filled(Units.cells, 0),
        difficulty: Difficulty.fromId(readString(json['difficulty'])),
        seed: readInt(json['seed']),
        elapsedSeconds: readCount(json['elapsed']),
        mistakes: readCount(json['mistakes']),
        silentMistakes: readCount(json['silentMistakes']),
        hintsUsed: readCount(json['hints']),
        startedAt:
            DateTime.tryParse(readString(json['startedAt']) ?? '') ??
            DateTime.now(),
        selected: selected is int && selected >= 0 && selected < Units.cells
            ? selected
            : null,
        dailyKey: dailyKey != null && isDayKey(dailyKey) ? dailyKey : null,
        isCustom: readBool(json['custom'], false),
      );
    } catch (_) {
      // A snapshot we cannot read is a snapshot we throw away; the player gets
      // a fresh board instead of a crash loop.
      return null;
    }
  }

  /// Whether the three grids describe a game that can actually be finished. An
  /// edited backup could otherwise restore a board that is impossible to win.
  static bool _isPlayable(
    List<int> givens,
    List<int> solution,
    List<int> values,
  ) {
    if (givens.length != Units.cells ||
        solution.length != Units.cells ||
        values.length != Units.cells) {
      return false;
    }
    if (solution.contains(0) || !Solver.isConsistent(solution)) return false;
    for (var i = 0; i < Units.cells; i++) {
      if (givens[i] == 0) continue;
      if (givens[i] != solution[i] || values[i] != givens[i]) return false;
    }
    return true;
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
