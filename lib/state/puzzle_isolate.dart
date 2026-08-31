import 'package:flutter/foundation.dart';

import '../data/models/game_snapshot.dart';
import '../engine/difficulty.dart';
import '../engine/generator.dart';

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
