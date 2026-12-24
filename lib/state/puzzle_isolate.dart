import 'package:flutter/foundation.dart';

import '../data/models/game_snapshot.dart';
import '../engine/difficulty.dart';
import '../engine/generator.dart';
import '../engine/solver.dart';

/// Puzzle generation off the UI thread.
///
/// Brutal grids can take a fraction of a second to find, which is long enough
/// to drop frames. Everything crossing the isolate boundary is a plain map, so
/// there is nothing that can fail to serialize.
Future<GameSnapshot> generateSnapshot({
  required Difficulty difficulty,
  int? seed,
  String? dailyKey,
}) async {
  final json = await compute(_generate, {
    'difficulty': difficulty.id,
    'seed': seed,
    'dailyKey': dailyKey,
  });
  return GameSnapshot.fromJson(json)!;
}

/// Same puzzle for the same calendar day, on every device.
Future<GameSnapshot> generateDaily(DateTime date, String dayKey) async {
  final json = await compute(_generateDaily, {
    'year': date.year,
    'month': date.month,
    'day': date.day,
    'dayKey': dayKey,
  });
  return GameSnapshot.fromJson(json)!;
}

/// Outcome of checking a hand-entered grid.
class CustomCheck {
  const CustomCheck({required this.solutions, this.puzzle});

  /// Capped at two: anything past one is already not a Sudoku.
  final int solutions;

  /// Set only when there is exactly one solution.
  final Puzzle? puzzle;
}

/// Validates and rates a hand-entered grid. All of it runs in the isolate:
/// a sparse grid can keep the solver busy long enough to freeze the screen.
Future<CustomCheck> checkCustom(List<int> givens) =>
    compute(_checkCustom, List<int>.of(givens));

CustomCheck _checkCustom(List<int> givens) {
  final solutions = Solver.countSolutions(givens, limit: 2);
  return CustomCheck(
    solutions: solutions,
    puzzle: solutions == 1 ? Generator.fromGivens(givens) : null,
  );
}

Map<String, dynamic> _generate(Map<String, dynamic> request) {
  final puzzle = Generator.generate(
    Difficulty.fromId(request['difficulty'] as String?),
    seed: request['seed'] as int?,
  );
  return GameSnapshot.fromPuzzle(
    puzzle,
    dailyKey: request['dailyKey'] as String?,
  ).toJson();
}

Map<String, dynamic> _generateDaily(Map<String, dynamic> request) {
  final date = DateTime.utc(
    request['year'] as int,
    request['month'] as int,
    request['day'] as int,
  );
  return GameSnapshot.fromPuzzle(
    Generator.daily(date),
    dailyKey: request['dayKey'] as String?,
  ).toJson();
}
