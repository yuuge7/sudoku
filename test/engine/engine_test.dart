import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/engine/difficulty.dart';
import 'package:sudoku/engine/generator.dart';
import 'package:sudoku/engine/hint_engine.dart';
import 'package:sudoku/engine/logic_solver.dart';
import 'package:sudoku/engine/solver.dart';
import 'package:sudoku/engine/technique.dart';
import 'package:sudoku/engine/units.dart';

List<int> parse(String s) =>
    s.split('').map((c) => c == '.' ? 0 : int.parse(c)).toList();

/// A classic newspaper-grade puzzle with one solution.
const _easy =
    '530070000600195000098000060800060003400803001700020006060000280000419005000080079';

/// "Platinum Blonde" — famously hard for naive solvers, still unique.
const _hard =
    '000000012000000003002300400001800005060070800000009000008500000900040500470006000';

// Mid-game boards where the next hint needs the rare techniques.
const _fiveStepBoard =
    '632005970700390000100672534900003000803706109007809040070004080000007002000530090';
const _tripleBoard =
    '800500090007000800200000307089600702002000609000200508008400000104020900305906080';
const _xWingRowsBoard =
    '081796054060415980549823167950048016106059408834167529418902605005684091690501840';
const _xWingColumnsBoard =
    '060020085070000060890006030630012598250068103080003620016000002020647019940231056';

void main() {
  group('units', () {
    test('every cell has 20 peers', () {
      for (var i = 0; i < Units.cells; i++) {
        expect(Units.peers[i].length, 20, reason: 'cell $i');
      }
    });

    test('bit helpers round-trip', () {
      expect(Units.countBits(Units.allDigits), 9);
      expect(Units.firstDigit(Units.maskOf(7)), 7);
      expect(Units.digitsOf(Units.maskOf(2) | Units.maskOf(5)), [2, 5]);
    });
  });

  group('solver', () {
    test('solves an easy grid', () {
      final solution = Solver.solve(parse(_easy));
      expect(solution, isNotNull);
      expect(solution!.contains(0), isFalse);
      for (final unit in Units.all) {
        expect(unit.map((i) => solution[i]).toSet().length, 9);
      }
    });

    test('solves a hard grid', () {
      expect(Solver.solve(parse(_hard)), isNotNull);
    });

    test('uniqueness gate', () {
      expect(Solver.hasUniqueSolution(parse(_easy)), isTrue);
      // Empty grid has billions of answers; the counter stops at the limit.
      expect(Solver.countSolutions(List.filled(81, 0), limit: 2), 2);
    });

    test('rejects an inconsistent grid', () {
      final broken = parse(_easy)..[1] = 5; // duplicate 5 in row 1
      expect(Solver.isConsistent(broken), isFalse);
      expect(Solver.countSolutions(broken), 0);
    });
  });

  group('logic solver', () {
    test('finishes an easy grid with singles only', () {
      final report = LogicSolver(parse(_easy)).run();
      expect(report.solved, isTrue);
      expect(report.hardest.rank, lessThanOrEqualTo(1));
    });

    test('never places a digit that breaks the solution', () {
      final solution = Solver.solve(parse(_hard))!;
      final solver = LogicSolver(parse(_hard));
      for (var i = 0; i < 60; i++) {
        final step = solver.nextStep();
        if (step == null) break;
        if (step.isPlacement) {
          expect(
            solution[step.index!],
            step.digit,
            reason: 'bad ${step.technique.label} at ${step.index}',
          );
        }
        solver.apply(step);
      }
    });
  });

  group('generator', () {
    for (final difficulty in Difficulty.values) {
      test('${difficulty.name}: unique, logical, on-target', () {
        for (final seed in [1, 2, 3]) {
          final puzzle = Generator.generate(difficulty, seed: seed);

          expect(
            Solver.hasUniqueSolution(puzzle.givens),
            isTrue,
            reason: '${difficulty.name} seed $seed is not unique',
          );
          expect(puzzle.clueCount, greaterThanOrEqualTo(difficulty.minClues));
          expect(
            puzzle.hardest.rank,
            lessThanOrEqualTo(difficulty.maxRank),
            reason: '${difficulty.name} seed $seed is too hard',
          );

          // Every shipped puzzle must be finishable without guessing.
          final report = LogicSolver(puzzle.givens).run();
          expect(
            report.solved,
            isTrue,
            reason: '${difficulty.name} seed $seed needs guessing',
          );

          // Givens must agree with the stated solution.
          for (var i = 0; i < Units.cells; i++) {
            if (puzzle.givens[i] != 0) {
              expect(puzzle.givens[i], puzzle.solution[i]);
            }
          }
        }
      });
    }

    test('same seed gives the same puzzle', () {
      final a = Generator.generate(Difficulty.medium, seed: 42);
      final b = Generator.generate(Difficulty.medium, seed: 42);
      expect(a.givens, b.givens);
    });

    test('daily is stable per date', () {
      final date = DateTime.utc(2026, 8, 30);
      expect(Generator.daily(date).givens, Generator.daily(date).givens);
    });

    test('daily never exceeds medium, and weekends stay easy', () {
      // A streak has to be reachable: no daily may outrank Medium, and the two
      // days people are most likely to play casually are the gentlest.
      final monday = DateTime.utc(2026, 8, 31);
      for (var i = 0; i < 7; i++) {
        final day = monday.add(Duration(days: i));
        expect(
          Generator.dailyDifficulty(day).maxRank,
          lessThanOrEqualTo(Difficulty.medium.maxRank),
          reason: 'weekday ${day.weekday} is too hard for a daily',
        );
      }
      expect(Generator.dailyDifficulty(monday), Difficulty.easy);
      expect(
        Generator.dailyDifficulty(monday.add(const Duration(days: 5))),
        Difficulty.easy,
      ); // Saturday
      expect(
        Generator.dailyDifficulty(monday.add(const Duration(days: 6))),
        Difficulty.easy,
      ); // Sunday
    });

    test('the ladder stays gentle and monotone', () {
      // The tiers were eased deliberately: a half-hour Medium is a game people
      // abandon halfway. Each step up may add at most one technique and must
      // hand out fewer clues, and the two entry tiers must never need anything
      // cleverer than a hidden single.
      final ladder = Difficulty.values;
      for (var i = 1; i < ladder.length; i++) {
        final lower = ladder[i - 1];
        final upper = ladder[i];
        expect(
          upper.maxRank,
          greaterThan(lower.maxRank),
          reason: '${upper.name} must be harder than ${lower.name}',
        );
        expect(
          upper.minClues,
          lessThan(lower.minClues),
          reason: '${upper.name} must be sparser than ${lower.name}',
        );
      }
      expect(Difficulty.casual.maxRank, Technique.nakedSingle.rank);
      expect(Difficulty.easy.maxRank, Technique.hiddenSingle.rank);
      expect(Difficulty.medium.maxRank, Technique.lockedCandidates.rank);
      expect(Difficulty.easy.minClues, greaterThanOrEqualTo(38));
      expect(Difficulty.medium.minClues, greaterThanOrEqualTo(32));
    });

    test('rate agrees with the tier ceilings', () {
      // A custom grid must land in the same tier the generator would have used
      // for it, so the two mappings have to move together.
      for (final technique in Technique.values) {
        if (technique == Technique.guess) continue;
        final tier = Difficulty.rate(
          SolveReport(
            solved: true,
            hardest: technique,
            counts: {technique: 1},
            steps: 1,
          ),
        );
        expect(
          technique.rank,
          lessThanOrEqualTo(tier.maxRank),
          reason: '${technique.label} rated ${tier.name}, which caps lower',
        );
      }
    });

    test('custom grids are validated', () {
      expect(Generator.fromGivens(parse(_easy)), isNotNull);
      expect(Generator.fromGivens(List.filled(81, 0)), isNull);
      expect(Generator.fromGivens(parse(_easy)..[1] = 5), isNull);
    });
  });

  group('hints', () {
    test('points at a wrong digit before anything else', () {
      final board = parse(_easy);
      final solution = Solver.solve(board)!;
      final empty = board.indexOf(0);
      board[empty] = solution[empty] == 9 ? 1 : 9;

      final hint = HintEngine.next(board, solution);
      expect(hint, isNotNull);
      expect(hint!.kind, HintKind.mistake);
      expect(hint.index, empty);
    });

    test('suggests a correct placement with a reason', () {
      final board = parse(_easy);
      final solution = Solver.solve(board)!;
      final hint = HintEngine.next(board, solution);
      expect(hint, isNotNull);
      expect(hint!.kind, HintKind.placement);
      expect(hint.digit, solution[hint.index]);
      expect(hint.steps.last.digit, hint.digit);
      expect(hint.steps.last.index, hint.index);
    });

    test('every step is sound, needed and in order', () {
      final seen = <Technique>{};
      var multiStep = 0;
      final boards = [
        _fiveStepBoard,
        _tripleBoard,
        _xWingRowsBoard,
        _xWingColumnsBoard,
        for (var seed = 1; seed <= 4; seed++)
          Generator.generate(Difficulty.hard, seed: seed).givens.join(),
      ];
      for (final text in boards) {
        final board = parse(text);
        final solution = Solver.solve(board)!;
        while (board.contains(0)) {
          final hint = HintEngine.next(board, solution)!;
          expect(hint.digit, solution[hint.index]);
          expect(hint.steps, isNotEmpty);
          if (hint.steps.length > 1) multiStep++;

          bool follows(Iterable<LogicalStep> steps) {
            final solver = LogicSolver(board);
            for (final step in steps) {
              if (!solver.holds(step)) return false;
              solver.apply(step);
            }
            return true;
          }

          expect(follows(hint.steps), isTrue);
          for (final step in hint.steps) {
            seen.add(step.technique);
            for (final (index, digit) in step.eliminations) {
              expect(solution[index], isNot(digit));
            }
            if (step == hint.steps.last) continue;
            expect(
              follows(hint.steps.where((s) => s != step)),
              isFalse,
              reason: 'an explanation should not wander off: $step',
            );
          }
          board[hint.index] = hint.digit!;
        }
      }
      expect(multiStep, greaterThan(0));
      expect(
        seen,
        containsAll(Technique.values.where((t) => t != Technique.guess)),
      );
    });
  });
}
