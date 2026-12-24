import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/l10n/app_localizations.dart';

void main() {
  test('counts read correctly in English', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.daysSolved(1), '1 DAY SOLVED');
    expect(en.daysSolved(0), '0 DAYS SOLVED');
    expect(
      en.shareResult('EASY', '02:00', 1, 0),
      'Sudoku · EASY solved in 02:00 with 1 mistake and 0 hints.',
    );
  });

  test('counts read correctly in Romanian', () {
    final ro = lookupAppLocalizations(const Locale('ro'));
    expect(ro.daysSolved(1), '1 ZI REZOLVATĂ');
    expect(ro.daysSolved(5), '5 ZILE REZOLVATE');
    expect(ro.daysSolved(20), '20 DE ZILE REZOLVATE');
    expect(ro.importBody(1, 101), startsWith('1 zi de istoric și 101 jocuri'));
  });
}
