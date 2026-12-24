import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/app_settings.dart';
import 'package:sudoku/data/models/game_snapshot.dart';
import 'package:sudoku/data/models/stats.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/generator.dart';
import 'package:sudoku/engine/hint_engine.dart';
import 'package:sudoku/engine/solver.dart';
import 'package:sudoku/engine/units.dart';
import 'package:sudoku/state/game_controller.dart';
import 'package:sudoku/state/providers.dart';
import 'package:sudoku/state/puzzle_isolate.dart';

import '../helpers.dart';

const _easy =
    '530070000600195000098000060800060003400803001700020006060000280000419005000080079';

List<int> _parse(String s) => s.split('').map(int.parse).toList();

void main() {
  late Directory dir;
  late ProviderContainer container;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
    await HiveBoxes.box(HiveBoxes.settings)
        .put('settings', const AppSettings(haptics: false).toJson());
    container = ProviderContainer();
  });

  tearDown(() async {
    container.dispose();
    await closeTestHive(dir);
  });

  GameUiState state() => container.read(gameProvider);
  GameController controller() => container.read(gameProvider.notifier);

  GameController start() =>
      controller()..startCustom(Generator.fromGivens(_parse(_easy))!);

  void setLimit(int limit) => container
      .read(settingsProvider.notifier)
      .update((s) => s.copyWith(mistakeLimit: limit));

  List<int> wrongDigitsFor(int index) => [
    for (var d = 1; d <= 9; d++)
      if (d != state().snapshot!.solution[index]) d,
  ];

  void solve(GameController game) {
    final snapshot = state().snapshot!;
    for (var i = 0; i < Units.cells; i++) {
      if (state().snapshot!.values[i] == snapshot.solution[i]) continue;
      game.select(i);
      game.placeDigit(snapshot.solution[i]);
    }
  }

  /// Recording a result goes through real file writes, so wait for it to land.
  Future<void> untilPlayed(int games) async {
    for (var i = 0; i < 200; i++) {
      final played = container.read(statsProvider).totalPlayed;
      final days = container.read(activityProvider).values;
      final logged = days.fold(0, (sum, day) => sum + day.games);
      if (played >= games && logged >= games) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the result was never recorded');
  }

  /// Puts a scored (not custom) game on the board without generating one.
  Future<void> resumeScored({int elapsed = 0}) async {
    final json = GameSnapshot.fromPuzzle(
      Generator.fromGivens(_parse(_easy))!,
    ).toJson()..['elapsed'] = elapsed;
    await HiveBoxes.box(HiveBoxes.game).put('current', json);
    expect(controller().resumeSaved(), isTrue);
  }

  test('the Continue card follows the game that was just left', () {
    final game = start();
    expect(container.read(savedSnapshotProvider)!.filledCount, 30);

    game.requestHint();
    game.applyHint();
    game.leave();

    expect(container.read(savedSnapshotProvider)!.filledCount, 31);
  });

  test('leaving while a puzzle generates keeps the saved game', () async {
    start().leave();
    final pending = controller().startNew(Difficulty.casual);
    controller().leave();
    await pending;

    expect(state().status, GameStatus.idle);
    expect(container.read(savedSnapshotProvider)!.isCustom, isTrue);
  });

  test('only the last of two overlapping requests is installed', () async {
    final first = controller().startNew(Difficulty.casual);
    final second = controller().startNew(Difficulty.easy);
    await Future.wait([first, second]);

    expect(state().snapshot!.difficulty, Difficulty.easy);
  });

  test('a puzzle that lands in the background starts paused', () async {
    final pending = controller().startNew(Difficulty.casual);
    controller().suspend();
    await pending;

    expect(state().paused, isTrue);
  });

  test('nothing on the board changes while paused', () {
    final game = start();
    final index = state().snapshot!.values.indexOf(0);
    game.select(index);
    game.toggleNote(1);
    game.setPaused(true);
    final before = state().snapshot!.toJson();

    game.toggleNote(2);
    game.erase();
    game.undo();
    game.requestHint();

    expect(state().snapshot!.toJson(), before);
  });

  test('a long hint is walked through one step at a time, for one hint', () {
    // Needs locked candidates or harder somewhere, so some hint has steps.
    final puzzle = Generator.generate(Difficulty.hard, seed: 1);
    final game = controller()..startCustom(puzzle);
    while (true) {
      final snapshot = state().snapshot!;
      final hint = HintEngine.next(snapshot.values, snapshot.solution)!;
      if (hint.steps.length > 1) break;
      game
        ..select(hint.index)
        ..placeDigit(hint.digit!);
    }

    game.requestHint();
    final hint = state().hint!;
    expect(state().hintStep, 0);
    expect(state().snapshot!.selected, isNull);

    for (var i = 1; i < hint.steps.length; i++) {
      game.nextHintStep();
      expect(state().hintStep, i);
    }
    expect(state().snapshot!.selected, hint.index);
    game.nextHintStep();
    expect(state().hintStep, hint.steps.length - 1);
    expect(state().snapshot!.hintsUsed, 1);

    game.applyHint();
    expect(state().snapshot!.values[hint.index], hint.digit);
    expect(state().hint, isNull);

    // The board moved on, so the next one is a new hint.
    game.requestHint();
    expect(state().snapshot!.hintsUsed, 2);
    expect(state().hintStep, 0);
  });

  test('a hint that was closed reopens for free until a digit changes', () {
    // The first step out of five.
    final board =
        '632005970700390000100672534900003000803706109007809040070004080000007002000530090';
    final game = controller()
      ..startCustom(Generator.fromGivens(_parse(board))!);
    final allowance = state().hintsLeft;
    game
      ..requestHint()
      ..nextHintStep();
    final hint = state().hint!;
    expect(hint.steps, hasLength(5));

    // Looking at a cell and writing a note both close the banner.
    game
      ..select(hint.steps.first.focus.first)
      ..toggleNote(2);
    expect(state().hint, isNull);
    game.requestHint();
    expect(state().hint, same(hint));
    expect(state().hintStep, 1);
    expect(state().snapshot!.hintsUsed, 1);

    // Declining leaves the cursor on the cell, ready for a digit.
    game.dismissHint();
    expect(state().hint, isNull);
    expect(state().snapshot!.selected, hint.index);

    // Even the very last hint can be read again.
    for (var i = 1; i < allowance; i++) {
      game
        ..requestHint()
        ..applyHint()
        ..requestHint();
    }
    expect(state().hintsLeft, 0);
    expect(state().hint, isNotNull);
    game.dismissHint();
    expect(state().canHint, isTrue);
    game.requestHint();
    expect(state().hint, isNotNull);
    game.applyHint();
    expect(state().canHint, isFalse);
  });

  test('asking again while a hint is showing costs nothing', () {
    final game = start();
    game.requestHint();
    game.requestHint();
    expect(state().snapshot!.hintsUsed, 1);
  });

  test('a lowered mistake limit does not turn a right move into a loss', () {
    setLimit(5);
    final game = start();
    final index = state().snapshot!.values.indexOf(0);
    final wrong = wrongDigitsFor(index);
    game.select(index);
    for (final digit in wrong.take(4)) {
      game.placeDigit(digit);
    }

    setLimit(3);
    game.placeDigit(state().snapshot!.solution[index]);
    expect(state().status, GameStatus.playing);

    game.placeDigit(wrong.first);
    expect(state().status, GameStatus.lost);
  });

  test('a run with the limit off is not flawless after a mistake', () async {
    setLimit(0);
    await resumeScored();
    final game = controller();
    final index = state().snapshot!.values.indexOf(0);
    game.select(index);
    game.placeDigit(wrongDigitsFor(index).first);
    expect(state().wrong, isEmpty, reason: 'a zen run is not told');

    solve(game);
    await untilPlayed(1);
    expect(state().status, GameStatus.won);
    expect(container.read(statsProvider).totalWon, 1);
    expect(container.read(statsProvider).totalFlawless, 0);
  });

  test('mistakes nobody pointed out never count towards the limit', () {
    setLimit(0);
    final game = start();
    final index = state().snapshot!.values.indexOf(0);
    final wrong = wrongDigitsFor(index);
    game.select(index);
    for (final digit in wrong.take(6)) {
      game.placeDigit(digit);
    }
    game.leave();

    setLimit(3);
    game.resumeSaved();
    expect(state().snapshot!.mistakes, 0);
    expect(state().snapshot!.totalMistakes, 6);
    game.placeDigit(wrong.first);
    expect(state().snapshot!.mistakes, 1);
    expect(state().status, GameStatus.playing);
  });

  test('a custom grid that is already full ends at once', () {
    controller().startCustom(
      Generator.fromGivens(Solver.solve(_parse(_easy))!)!,
    );
    expect(state().status, GameStatus.won);
  });

  test('the completion flash still clears after the winning move', () async {
    final game = start();
    solve(game);
    expect(state().flash, isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(state().flash, isEmpty);
  });

  test(
    'a record has to beat the old best, and custom grids never do',
    () async {
      final difficulty = Generator.fromGivens(_parse(_easy))!.difficulty;
      final seed = GameResult(
        difficulty: difficulty,
        seconds: 100,
        mistakes: 0,
        hintsUsed: 0,
        won: true,
        finishedAt: DateTime(2026, 5, 4, 12),
      );
      await container.read(statsProvider.notifier).record(seed);
      await container.read(activityProvider.notifier).record(seed);

      await resumeScored(elapsed: 100);
      solve(controller());
      expect(state().isRecord, isFalse, reason: 'a tie is not a record');
      await untilPlayed(2);

      await resumeScored(elapsed: 90);
      solve(controller());
      expect(state().isRecord, isTrue);
      await untilPlayed(3);

      solve(start());
      expect(state().status, GameStatus.won);
      expect(state().isRecord, isFalse, reason: 'custom games are not scored');
    },
  );

  test('hand-entered grids are checked off the UI thread', () async {
    final good = await checkCustom(_parse(_easy));
    expect(good.solutions, 1);
    expect(good.puzzle!.difficulty, isNotNull);

    final open = await checkCustom(List.filled(81, 0));
    expect(open.solutions, 2);
    expect(open.puzzle, isNull);
  });
}
