import 'technique.dart';
import 'units.dart';

/// What a full logical solve looked like: used for difficulty rating and to
/// prove a puzzle is solvable without guessing.
class SolveReport {
  const SolveReport({
    required this.solved,
    required this.hardest,
    required this.counts,
    required this.steps,
  });

  /// True when the puzzle was finished with the techniques below alone.
  final bool solved;

  /// Hardest technique the solve needed. [Technique.guess] means the logical
  /// solver ran out of ideas before finishing.
  final Technique hardest;

  final Map<Technique, int> counts;
  final int steps;

  /// Weighted difficulty score; harder techniques count quadratically more.
  int get score => counts.entries.fold(
    0,
    (sum, e) => sum + (e.key.rank + 1) * (e.key.rank + 1) * e.value,
  );
}

/// Solves a grid the way a person would, one named technique at a time.
///
/// Techniques are attempted in [Technique.rank] order, so [nextStep] always
/// returns the easiest available move — which is exactly what a hint should be.
class LogicSolver {
  LogicSolver(List<int> grid)
    : grid = List<int>.of(grid),
      candidates = List<int>.filled(Units.cells, 0) {
    _seedCandidates();
  }

  final List<int> grid;
  final List<int> candidates;

  void _seedCandidates() {
    for (var i = 0; i < Units.cells; i++) {
      if (grid[i] != 0) {
        candidates[i] = 0;
        continue;
      }
      var mask = Units.allDigits;
      for (final peer in Units.peers[i]) {
        final digit = grid[peer];
        if (digit != 0) mask &= ~Units.maskOf(digit);
      }
      candidates[i] = mask;
    }
  }

  bool get isSolved => !grid.contains(0);

  /// True when some empty cell has no candidate left — the grid is broken.
  bool get isDead {
    for (var i = 0; i < Units.cells; i++) {
      if (grid[i] == 0 && candidates[i] == 0) return true;
    }
    return false;
  }

  void place(int index, int digit) {
    grid[index] = digit;
    candidates[index] = 0;
    final bit = Units.maskOf(digit);
    for (final peer in Units.peers[index]) {
      candidates[peer] &= ~bit;
    }
  }

  void apply(LogicalStep step) {
    if (step.isPlacement) {
      place(step.index!, step.digit!);
      return;
    }
    for (final (index, digit) in step.eliminations) {
      candidates[index] &= ~Units.maskOf(digit);
    }
  }

  /// Whether the reasoning behind [step] is sound on the grid as it stands.
  ///
  /// A step found later in a solve leans on the eliminations made before it;
  /// this is what tells which of those it really needed.
  bool holds(LogicalStep step) {
    bool confined(int digit, int unitId) => Units.all[unitId].every(
      (i) =>
          grid[i] != digit &&
          (candidates[i] & Units.maskOf(digit) == 0 || step.focus.contains(i)),
    );
    switch (step.technique) {
      case Technique.nakedSingle:
        return candidates[step.index!] == Units.maskOf(step.digit!);
      case Technique.hiddenSingle:
      case Technique.lockedCandidates:
        return confined(step.digit!, step.units.first);
      case Technique.nakedPair:
      case Technique.nakedTriple:
        final allowed = step.digits.fold(0, (m, d) => m | Units.maskOf(d));
        return step.focus.every((i) => candidates[i] & ~allowed == 0);
      case Technique.hiddenPair:
        return step.digits.every((d) => confined(d, step.units.first));
      case Technique.xWing:
        return confined(step.digit!, step.units[0]) &&
            confined(step.digit!, step.units[1]);
      case Technique.guess:
        return false;
    }
  }

  /// The easiest move available, or `null` when nothing logical is left.
  LogicalStep? nextStep() {
    for (final finder in _finders) {
      final step = finder();
      if (step != null) return step;
    }
    return null;
  }

  late final List<LogicalStep? Function()> _finders = [
    _nakedSingle,
    _hiddenSingle,
    _lockedCandidates,
    _nakedPair,
    _hiddenPair,
    _nakedTriple,
    _xWing,
  ];

  /// Runs to completion (or until stuck) and reports what it took.
  SolveReport run({int maxSteps = 400}) {
    final counts = <Technique, int>{};
    var hardest = Technique.nakedSingle;
    var steps = 0;

    while (!isSolved && steps < maxSteps) {
      if (isDead) break;
      final step = nextStep();
      if (step == null) break;
      apply(step);
      counts.update(step.technique, (v) => v + 1, ifAbsent: () => 1);
      if (step.technique.rank > hardest.rank) hardest = step.technique;
      steps++;
    }

    final solved = isSolved;
    return SolveReport(
      solved: solved,
      hardest: solved ? hardest : Technique.guess,
      counts: counts,
      steps: steps,
    );
  }

  // --------------------------------------------------------------- techniques

  LogicalStep? _nakedSingle() {
    for (var i = 0; i < Units.cells; i++) {
      if (grid[i] != 0) continue;
      if (Units.countBits(candidates[i]) != 1) continue;
      final digit = Units.firstDigit(candidates[i]);
      return LogicalStep(
        technique: Technique.nakedSingle,
        index: i,
        digit: digit,
        focus: [i],
        explanation: '$digit is the only digit left for ${cellName(i)}.',
      );
    }
    return null;
  }

  LogicalStep? _hiddenSingle() {
    for (var unitId = 0; unitId < Units.all.length; unitId++) {
      final unit = Units.all[unitId];
      for (var digit = 1; digit <= Units.side; digit++) {
        final bit = Units.maskOf(digit);
        var spot = -1;
        var count = 0;
        var alreadyPlaced = false;
        for (final index in unit) {
          if (grid[index] == digit) {
            alreadyPlaced = true;
            break;
          }
          if (grid[index] == 0 && candidates[index] & bit != 0) {
            spot = index;
            count++;
          }
        }
        if (alreadyPlaced || count != 1) continue;
        return LogicalStep(
          technique: Technique.hiddenSingle,
          index: spot,
          digit: digit,
          focus: [spot],
          units: [unitId],
          explanation:
              '$digit fits nowhere else in ${Units.unitName(unitId)}, '
              'so it goes in ${cellName(spot)}.',
        );
      }
    }
    return null;
  }

  /// Pointing (box to line) and claiming (line to box).
  LogicalStep? _lockedCandidates() {
    // Pointing: within a box, a digit confined to one row or column clears the
    // rest of that line.
    for (var b = 0; b < Units.side; b++) {
      final box = Units.boxes[b];
      for (var digit = 1; digit <= Units.side; digit++) {
        final bit = Units.maskOf(digit);
        final spots = box
            .where((i) => grid[i] == 0 && candidates[i] & bit != 0)
            .toList();
        if (spots.length < 2) continue;

        final rows = spots.map(Units.rowOf).toSet();
        final cols = spots.map(Units.colOf).toSet();

        if (rows.length == 1) {
          final removals = _removalsOutside(
            Units.rows[rows.first],
            spots,
            digit,
          );
          if (removals.isNotEmpty) {
            return LogicalStep(
              technique: Technique.lockedCandidates,
              digit: digit,
              eliminations: removals,
              focus: spots,
              units: [Units.side * 2 + b, rows.first],
              explanation:
                  'In box ${b + 1}, $digit only fits in row '
                  '${rows.first + 1}, so it is gone from the rest of that row.',
            );
          }
        }
        if (cols.length == 1) {
          final removals = _removalsOutside(
            Units.cols[cols.first],
            spots,
            digit,
          );
          if (removals.isNotEmpty) {
            return LogicalStep(
              technique: Technique.lockedCandidates,
              digit: digit,
              eliminations: removals,
              focus: spots,
              units: [Units.side * 2 + b, Units.side + cols.first],
              explanation:
                  'In box ${b + 1}, $digit only fits in column '
                  '${cols.first + 1}, so it is gone from the rest of that column.',
            );
          }
        }
      }
    }

    // Claiming: within a row or column, a digit confined to one box clears the
    // rest of that box.
    for (var unitId = 0; unitId < Units.side * 2; unitId++) {
      final unit = Units.all[unitId];
      for (var digit = 1; digit <= Units.side; digit++) {
        final bit = Units.maskOf(digit);
        final spots = unit
            .where((i) => grid[i] == 0 && candidates[i] & bit != 0)
            .toList();
        if (spots.length < 2) continue;
        final boxes = spots.map(Units.boxOf).toSet();
        if (boxes.length != 1) continue;
        final removals = _removalsOutside(
          Units.boxes[boxes.first],
          spots,
          digit,
        );
        if (removals.isEmpty) continue;
        return LogicalStep(
          technique: Technique.lockedCandidates,
          digit: digit,
          eliminations: removals,
          focus: spots,
          units: [unitId, Units.side * 2 + boxes.first],
          explanation:
              'In ${Units.unitName(unitId)}, $digit only fits inside '
              'box ${boxes.first + 1}, so it is gone from the rest of that box.',
        );
      }
    }
    return null;
  }

  List<(int, int)> _removalsOutside(List<int> unit, List<int> keep, int digit) {
    final bit = Units.maskOf(digit);
    final out = <(int, int)>[];
    for (final index in unit) {
      if (keep.contains(index) || grid[index] != 0) continue;
      if (candidates[index] & bit != 0) out.add((index, digit));
    }
    return out;
  }

  LogicalStep? _nakedPair() {
    for (var unitId = 0; unitId < Units.all.length; unitId++) {
      final unit = Units.all[unitId];
      final open = unit
          .where((i) => grid[i] == 0 && candidates[i] != 0)
          .toList();
      for (var a = 0; a < open.length; a++) {
        if (Units.countBits(candidates[open[a]]) != 2) continue;
        for (var b = a + 1; b < open.length; b++) {
          if (candidates[open[b]] != candidates[open[a]]) continue;
          final pair = [open[a], open[b]];
          final digits = Units.digitsOf(candidates[open[a]]);
          final removals = <(int, int)>[];
          for (final index in open) {
            if (pair.contains(index)) continue;
            for (final digit in digits) {
              if (candidates[index] & Units.maskOf(digit) != 0) {
                removals.add((index, digit));
              }
            }
          }
          if (removals.isEmpty) continue;
          return LogicalStep(
            technique: Technique.nakedPair,
            eliminations: removals,
            focus: pair,
            units: [unitId],
            digits: digits,
            explanation:
                '${cellName(pair[0])} and ${cellName(pair[1])} hold only '
                '${digits.join(' and ')}, so no other cell in '
                '${Units.unitName(unitId)} can use them.',
          );
        }
      }
    }
    return null;
  }

  LogicalStep? _hiddenPair() {
    for (var unitId = 0; unitId < Units.all.length; unitId++) {
      final unit = Units.all[unitId];
      final places = <int, List<int>>{};
      for (var digit = 1; digit <= Units.side; digit++) {
        final bit = Units.maskOf(digit);
        final spots = unit
            .where((i) => grid[i] == 0 && candidates[i] & bit != 0)
            .toList();
        if (spots.length == 2) places[digit] = spots;
      }
      final digits = places.keys.toList();
      for (var a = 0; a < digits.length; a++) {
        for (var b = a + 1; b < digits.length; b++) {
          final first = places[digits[a]]!;
          final second = places[digits[b]]!;
          if (first[0] != second[0] || first[1] != second[1]) continue;
          final keepMask = Units.maskOf(digits[a]) | Units.maskOf(digits[b]);
          final removals = <(int, int)>[];
          for (final index in first) {
            for (final digit in Units.digitsOf(candidates[index] & ~keepMask)) {
              removals.add((index, digit));
            }
          }
          if (removals.isEmpty) continue;
          return LogicalStep(
            technique: Technique.hiddenPair,
            eliminations: removals,
            focus: first,
            units: [unitId],
            digits: [digits[a], digits[b]],
            explanation:
                '${digits[a]} and ${digits[b]} fit only in '
                '${cellName(first[0])} and ${cellName(first[1])} within '
                '${Units.unitName(unitId)}, so those two cells hold nothing else.',
          );
        }
      }
    }
    return null;
  }

  LogicalStep? _nakedTriple() {
    for (var unitId = 0; unitId < Units.all.length; unitId++) {
      final unit = Units.all[unitId];
      final open = unit.where((i) {
        if (grid[i] != 0) return false;
        final n = Units.countBits(candidates[i]);
        return n >= 2 && n <= 3;
      }).toList();
      if (open.length < 3) continue;
      for (var a = 0; a < open.length; a++) {
        for (var b = a + 1; b < open.length; b++) {
          for (var c = b + 1; c < open.length; c++) {
            final trio = [open[a], open[b], open[c]];
            final union =
                candidates[trio[0]] | candidates[trio[1]] | candidates[trio[2]];
            if (Units.countBits(union) != 3) continue;
            final digits = Units.digitsOf(union);
            final removals = <(int, int)>[];
            for (final index in unit) {
              if (trio.contains(index) || grid[index] != 0) continue;
              for (final digit in digits) {
                if (candidates[index] & Units.maskOf(digit) != 0) {
                  removals.add((index, digit));
                }
              }
            }
            if (removals.isEmpty) continue;
            return LogicalStep(
              technique: Technique.nakedTriple,
              eliminations: removals,
              focus: trio,
              units: [unitId],
              digits: digits,
              explanation:
                  '${digits.join(', ')} are locked into three cells of '
                  '${Units.unitName(unitId)}, so no other cell there can use them.',
            );
          }
        }
      }
    }
    return null;
  }

  LogicalStep? _xWing() {
    for (var digit = 1; digit <= Units.side; digit++) {
      final bit = Units.maskOf(digit);

      // Two rows where the digit sits in exactly the same two columns.
      final rowSpots = <int, List<int>>{};
      for (var r = 0; r < Units.side; r++) {
        final spots = Units.rows[r]
            .where((i) => grid[i] == 0 && candidates[i] & bit != 0)
            .toList();
        if (spots.length == 2) rowSpots[r] = spots;
      }
      final rows = rowSpots.keys.toList();
      for (var a = 0; a < rows.length; a++) {
        for (var b = a + 1; b < rows.length; b++) {
          final first = rowSpots[rows[a]]!;
          final second = rowSpots[rows[b]]!;
          if (Units.colOf(first[0]) != Units.colOf(second[0]) ||
              Units.colOf(first[1]) != Units.colOf(second[1])) {
            continue;
          }
          final corners = [...first, ...second];
          final removals = <(int, int)>[];
          for (final col in [Units.colOf(first[0]), Units.colOf(first[1])]) {
            for (final index in Units.cols[col]) {
              if (corners.contains(index) || grid[index] != 0) continue;
              if (candidates[index] & bit != 0) removals.add((index, digit));
            }
          }
          if (removals.isEmpty) continue;
          return LogicalStep(
            technique: Technique.xWing,
            digit: digit,
            eliminations: removals,
            focus: corners,
            units: [
              rows[a],
              rows[b],
              Units.side + Units.colOf(first[0]),
              Units.side + Units.colOf(first[1]),
            ],
            explanation:
                '$digit forms an X-Wing on rows ${rows[a] + 1} and '
                '${rows[b] + 1}, clearing it from those two columns elsewhere.',
          );
        }
      }

      // The same shape rotated: two columns sharing the same two rows.
      final colSpots = <int, List<int>>{};
      for (var c = 0; c < Units.side; c++) {
        final spots = Units.cols[c]
            .where((i) => grid[i] == 0 && candidates[i] & bit != 0)
            .toList();
        if (spots.length == 2) colSpots[c] = spots;
      }
      final cols = colSpots.keys.toList();
      for (var a = 0; a < cols.length; a++) {
        for (var b = a + 1; b < cols.length; b++) {
          final first = colSpots[cols[a]]!;
          final second = colSpots[cols[b]]!;
          if (Units.rowOf(first[0]) != Units.rowOf(second[0]) ||
              Units.rowOf(first[1]) != Units.rowOf(second[1])) {
            continue;
          }
          final corners = [...first, ...second];
          final removals = <(int, int)>[];
          for (final row in [Units.rowOf(first[0]), Units.rowOf(first[1])]) {
            for (final index in Units.rows[row]) {
              if (corners.contains(index) || grid[index] != 0) continue;
              if (candidates[index] & bit != 0) removals.add((index, digit));
            }
          }
          if (removals.isEmpty) continue;
          return LogicalStep(
            technique: Technique.xWing,
            digit: digit,
            eliminations: removals,
            focus: corners,
            units: [
              Units.side + cols[a],
              Units.side + cols[b],
              Units.rowOf(first[0]),
              Units.rowOf(first[1]),
            ],
            explanation:
                '$digit forms an X-Wing on columns ${cols[a] + 1} and '
                '${cols[b] + 1}, clearing it from those two rows elsewhere.',
          );
        }
      }
    }
    return null;
  }
}
