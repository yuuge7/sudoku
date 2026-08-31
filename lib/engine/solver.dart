import 'dart:math';
import 'dart:typed_data';

import 'units.dart';

/// Bitmask backtracking solver with minimum-remaining-values cell selection.
///
/// Fast enough to run thousands of times during generation, and the
/// [countSolutions] gate is what guarantees every puzzle we ship has exactly
/// one answer.
class Solver {
  Solver._();

  /// Returns a solved copy of [grid], or `null` if it has no solution.
  ///
  /// Passing a [random] shuffles digit order, which is how the generator gets
  /// a different full grid every time from the same empty board.
  static List<int>? solve(List<int> grid, {Random? random}) {
    final state = _State.from(grid);
    if (state == null) return null;
    final found = <List<int>>[];
    state.search(limit: 1, out: found, random: random);
    return found.isEmpty ? null : found.first;
  }

  /// Number of solutions, counting no further than [limit].
  ///
  /// `countSolutions(grid, limit: 2) == 1` is the uniqueness test; stopping at
  /// two keeps it cheap on grids with astronomically many answers.
  static int countSolutions(List<int> grid, {int limit = 2}) {
    final state = _State.from(grid);
    if (state == null) return 0;
    return state.search(limit: limit, out: null, random: null);
  }

  /// Whether [grid] has exactly one solution.
  static bool hasUniqueSolution(List<int> grid) =>
      countSolutions(grid, limit: 2) == 1;

  /// Whether the placed digits in [grid] break no rule. Empty cells are ignored,
  /// so an unsolvable-but-legal grid still returns `true`.
  static bool isConsistent(List<int> grid) => _State.from(grid) != null;
}

class _State {
  _State(this.cells, this.rowMask, this.colMask, this.boxMask);

  final Uint8List cells;
  final Int32List rowMask;
  final Int32List colMask;
  final Int32List boxMask;

  /// Builds solver state, or `null` when [grid] already contains a duplicate.
  static _State? from(List<int> grid) {
    assert(grid.length == Units.cells);
    final cells = Uint8List(Units.cells);
    final rowMask = Int32List(Units.side);
    final colMask = Int32List(Units.side);
    final boxMask = Int32List(Units.side);
    for (var i = 0; i < Units.cells; i++) {
      final digit = grid[i];
      if (digit == 0) continue;
      final bit = Units.maskOf(digit);
      final r = Units.rowOf(i);
      final c = Units.colOf(i);
      final b = Units.boxOf(i);
      if (rowMask[r] & bit != 0 ||
          colMask[c] & bit != 0 ||
          boxMask[b] & bit != 0) {
        return null;
      }
      cells[i] = digit;
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;
    }
    return _State(cells, rowMask, colMask, boxMask);
  }

  int candidatesAt(int index) =>
      Units.allDigits &
      ~(rowMask[Units.rowOf(index)] |
          colMask[Units.colOf(index)] |
          boxMask[Units.boxOf(index)]);

  /// Depth-first search. Returns how many solutions were found, stopping at
  /// [limit]; each one is appended to [out] when that list is provided.
  int search({required int limit, List<List<int>>? out, Random? random}) {
    var best = -1;
    var bestCount = 10;
    for (var i = 0; i < Units.cells; i++) {
      if (cells[i] != 0) continue;
      final mask = candidatesAt(i);
      final count = Units.countBits(mask);
      // A dead cell means this branch is finished.
      if (count == 0) return 0;
      if (count < bestCount) {
        bestCount = count;
        best = i;
        if (count == 1) break;
      }
    }

    if (best == -1) {
      out?.add(Uint8List.fromList(cells));
      return 1;
    }

    var digits = Units.digitsOf(candidatesAt(best));
    if (random != null) digits.shuffle(random);

    final r = Units.rowOf(best);
    final c = Units.colOf(best);
    final b = Units.boxOf(best);
    var found = 0;
    for (final digit in digits) {
      final bit = Units.maskOf(digit);
      cells[best] = digit;
      rowMask[r] |= bit;
      colMask[c] |= bit;
      boxMask[b] |= bit;

      found += search(limit: limit - found, out: out, random: random);

      cells[best] = 0;
      rowMask[r] &= ~bit;
      colMask[c] &= ~bit;
      boxMask[b] &= ~bit;

      if (found >= limit) break;
    }
    return found;
  }
}
