import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/engine/hint_engine.dart';
import 'package:sudoku/engine/solver.dart';
import 'package:sudoku/engine/technique.dart';
import 'package:sudoku/l10n/app_localizations.dart';
import 'package:sudoku/utils/format.dart';

/// The sentence for one hand-made step, or for the hint on a real board.
Future<List<String>> _explain(
  WidgetTester tester,
  Hint hint, {
  String locale = 'en',
}) async {
  late List<String> lines;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          lines = [
            for (var i = 0; i < hint.steps.length; i++)
              hintExplanation(context, hint, i),
          ];
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pump();
  return lines;
}

Hint _hintFor(String board) {
  final values = board.split('').map(int.parse).toList();
  return HintEngine.next(values, Solver.solve(values)!)!;
}

Hint _single(LogicalStep step) => Hint(
  kind: HintKind.placement,
  index: 0,
  digit: 1,
  technique: step.technique,
  steps: [step],
);

void main() {
  testWidgets('a naked triple names its cells, digits and box', (tester) async {
    final hint = _hintFor(
      '800500090007000800200000307089600702002000609000200508008400000104020900305906080',
    );
    final lines = await _explain(tester, hint);
    expect(lines, hasLength(2));
    expect(
      lines.first,
      'R7C7, R9C7 and R9C9 can only hold 1, 2 and 4. '
      'So no other cell in box 9 can use those digits.',
    );
  });

  testWidgets('an X-Wing names its lines, both ways round', (tester) async {
    final rows = await _explain(
      tester,
      _hintFor(
        '081796054060415980549823167950048016106059408834167529418902605005684091690501840',
      ),
    );
    expect(
      rows.first,
      '3 has only two places in each of row 1 and row 8, and they line up. '
      'So 3 can go nowhere else in column 1 and column 7.',
    );

    final columns = await _explain(
      tester,
      _hintFor(
        '060020085070000060890006030630012598250068103080003620016000002020647019940231056',
      ),
    );
    expect(
      columns.first,
      '7 has only two places in each of column 5 and column 9, and they line '
      'up. So 7 can go nowhere else in row 3 and row 6.',
    );
  });

  testWidgets('the everyday techniques read as sentences', (tester) async {
    const locked = LogicalStep(
      technique: Technique.lockedCandidates,
      explanation: '',
      digit: 2,
      units: [25, 6],
    );
    const pair = LogicalStep(
      technique: Technique.hiddenPair,
      explanation: '',
      focus: [33, 35],
      units: [3],
      digits: [7, 8],
    );
    const hidden = LogicalStep(
      technique: Technique.hiddenSingle,
      explanation: '',
      index: 0,
      digit: 1,
      focus: [0],
      units: [9],
    );
    const naked = LogicalStep(
      technique: Technique.nakedSingle,
      explanation: '',
      index: 0,
      digit: 1,
      focus: [0],
    );

    Future<String> say(LogicalStep step, String locale) async =>
        (await _explain(tester, _single(step), locale: locale)).single;

    expect(
      await say(locked, 'en'),
      'Every place for 2 in box 8 is also in row 7. '
      'So no other cell in row 7 can be 2.',
    );
    expect(
      await say(pair, 'en'),
      '7 and 8 have only two places in row 4: R4C7 and R4C9. '
      'So those two cells cannot hold anything else.',
    );
    expect(
      await say(hidden, 'en'),
      'The only place for 1 in column 1 is R1C1.',
    );
    expect(
      await say(naked, 'en'),
      'The row, column and box of R1C1 already hold every digit except 1.',
    );
    expect(
      await say(locked, 'ro'),
      'Toate locurile pentru 2 din careul 8 sunt și în linia 7. '
      'Deci nicio altă celulă din linia 7 nu poate fi 2.',
    );
    expect(
      await say(hidden, 'ro'),
      'Singurul loc pentru 1 în coloana 1 este R1C1.',
    );
  });
}
