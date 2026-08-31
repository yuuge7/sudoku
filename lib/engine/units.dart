/// Index maths for a 9x9 Sudoku grid.
///
/// A grid is always a flat list of 81 values, `0` meaning "empty" and `1..9`
/// meaning a placed digit. Candidates are carried around as bitmasks where
/// bit `d - 1` is set when digit `d` is still possible.
library;

class Units {
  Units._();

  static const int side = 9;
  static const int boxSide = 3;
  static const int cells = 81;

  /// Every digit still possible, i.e. `000000001 1111 1111`.
  static const int allDigits = 0x1FF;

  static int rowOf(int index) => index ~/ side;
  static int colOf(int index) => index % side;
  static int boxOf(int index) => (index ~/ 27) * 3 + (index % side) ~/ 3;
  static int indexOf(int row, int col) => row * side + col;

  /// Bitmask for a single digit `1..9`.
  static int maskOf(int digit) => 1 << (digit - 1);

  /// Lowest digit present in [mask], or 0 when the mask is empty.
  static int firstDigit(int mask) {
    if (mask == 0) return 0;
    var d = 1;
    var m = mask;
    while (m & 1 == 0) {
      m >>= 1;
      d++;
    }
    return d;
  }

  /// Number of digits present in [mask].
  static int countBits(int mask) {
    var n = 0;
    var m = mask;
    while (m != 0) {
      m &= m - 1;
      n++;
    }
    return n;
  }

  /// All digits in [mask], ascending.
  static List<int> digitsOf(int mask) {
    final out = <int>[];
    for (var d = 1; d <= side; d++) {
      if (mask & maskOf(d) != 0) out.add(d);
    }
    return out;
  }

  static final List<List<int>> rows = List.unmodifiable(
    List.generate(
      side,
      (r) => List<int>.unmodifiable(List.generate(side, (c) => indexOf(r, c))),
    ),
  );

  static final List<List<int>> cols = List.unmodifiable(
    List.generate(
      side,
      (c) => List<int>.unmodifiable(List.generate(side, (r) => indexOf(r, c))),
    ),
  );

  static final List<List<int>> boxes = List.unmodifiable(
    List.generate(side, (b) {
      final baseRow = (b ~/ 3) * 3;
      final baseCol = (b % 3) * 3;
      return List<int>.unmodifiable(
        List.generate(side, (i) => indexOf(baseRow + i ~/ 3, baseCol + i % 3)),
      );
    }),
  );

  /// The 27 units: 9 rows, then 9 columns, then 9 boxes.
  static final List<List<int>> all = List.unmodifiable([
    ...rows,
    ...cols,
    ...boxes,
  ]);

  /// Indices into [all] of the three units a cell belongs to.
  static final List<List<int>> unitIdsOf = List.unmodifiable(
    List.generate(
      cells,
      (i) => List<int>.unmodifiable([
        rowOf(i),
        side + colOf(i),
        side * 2 + boxOf(i),
      ]),
    ),
  );

  /// The 20 cells that share a row, column or box with a given cell.
  static final List<List<int>> peers = List.unmodifiable(
    List.generate(cells, (i) {
      final set = <int>{};
      for (final unitId in unitIdsOf[i]) {
        set.addAll(all[unitId]);
      }
      set.remove(i);
      final list = set.toList()..sort();
      return List<int>.unmodifiable(list);
    }),
  );

  /// Human-readable cell name, e.g. `R4C7`.
  static String nameOf(int index) => 'R${rowOf(index) + 1}C${colOf(index) + 1}';

  /// Human-readable unit name, e.g. `row 4`, `column 7`, `box 5`.
  static String unitName(int unitId) {
    if (unitId < side) return 'row ${unitId + 1}';
    if (unitId < side * 2) return 'column ${unitId - side + 1}';
    return 'box ${unitId - side * 2 + 1}';
  }
}
