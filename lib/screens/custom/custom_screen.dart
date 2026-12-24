import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/solver.dart';
import '../../engine/units.dart';
import '../../state/game_controller.dart';
import '../../state/puzzle_isolate.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';
import '../game/game_screen.dart';
import '../game/replace_saved.dart';

/// Type in a grid from a newspaper.
///
/// Validation is strict on purpose: a puzzle with two answers is not a Sudoku,
/// and letting one through would break hints and mistake detection later.
class CustomScreen extends ConsumerStatefulWidget {
  const CustomScreen({super.key});

  @override
  ConsumerState<CustomScreen> createState() => _CustomScreenState();
}

class _CustomScreenState extends ConsumerState<CustomScreen> {
  final List<int> _values = List<int>.filled(Units.cells, 0);
  int _selected = 0;
  String? _error;
  bool _checking = false;

  int get _clueCount => _values.where((v) => v != 0).length;

  void _setDigit(int digit) {
    // The grid being checked is the grid that gets played.
    if (_checking) return;
    setState(() {
      _values[_selected] = _values[_selected] == digit ? 0 : digit;
      _error = null;
      // Walking forward after each entry makes typing a whole grid bearable.
      if (_values[_selected] != 0 && _selected < Units.cells - 1) _selected++;
    });
  }

  void _clear() {
    if (_checking) return;
    setState(() {
      _values.fillRange(0, Units.cells, 0);
      _error = null;
    });
  }

  Future<void> _validate() async {
    final l10n = context.l10n;
    if (_clueCount < 17) {
      setState(() => _error = l10n.tooFewClues);
      return;
    }
    if (!Solver.isConsistent(_values)) {
      setState(() => _error = l10n.invalidPuzzle);
      return;
    }

    setState(() => _checking = true);
    final check = await checkCustom(_values);
    if (!mounted) return;
    setState(() => _checking = false);

    if (check.solutions == 0) {
      setState(() => _error = l10n.noSolution);
      return;
    }
    if (check.solutions > 1) {
      setState(() => _error = l10n.notUnique);
      return;
    }

    final puzzle = check.puzzle;
    if (puzzle == null) {
      setState(() => _error = l10n.invalidPuzzle);
      return;
    }

    if (!await confirmReplaceSaved(context, ref) || !mounted) return;
    ref.read(gameProvider.notifier).startCustom(puzzle);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const GameScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrutalTopBar(
                title: l10n.customPuzzle,
                onBack: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.customIntro,
                style: BrutalType.body(t.ink.withValues(alpha: 0.7), size: 13),
              ),
              const SizedBox(height: 18),
              MediaQuery.withNoTextScaling(
                child: _EntryGrid(
                  values: _values,
                  selected: _selected,
                  onTap: (index) => setState(() => _selected = index),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: BrutalChip(
                          label: l10n.customCells('$_clueCount'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  BrutalButton(
                    label: l10n.clearAll,
                    dense: true,
                    icon: Icons.delete_outline,
                    onTap: _clear,
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                BrutalSurface(
                  color: t.danger,
                  offset: 3,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: BrutalType.label(t.onDanger, size: 11),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var digit = 1; digit <= 9; digit++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: digit == 9 ? 0 : 6),
                        child: BrutalPressable(
                          onTap: () => _setDigit(digit),
                          offset: 3,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            '$digit',
                            style: BrutalType.number(t.ink, size: 20),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              BrutalButton(
                label: _checking ? l10n.generating : l10n.validate,
                icon: Icons.play_arrow,
                expand: true,
                color: t.accent,
                enabled: !_checking,
                onTap: _validate,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryGrid extends StatelessWidget {
  const _EntryGrid({
    required this.values,
    required this.selected,
    required this.onTap,
  });

  final List<int> values;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.ink, width: BrutalTokens.frame),
          boxShadow: t.shadowAt(6),
        ),
        child: Column(
          children: [
            for (var row = 0; row < Units.side; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < Units.side; col++)
                      Expanded(
                        child: _EntryCell(
                          index: Units.indexOf(row, col),
                          value: values[Units.indexOf(row, col)],
                          selected: selected == Units.indexOf(row, col),
                          onTap: onTap,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EntryCell extends StatelessWidget {
  const _EntryCell({
    required this.index,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final int value;
  final bool selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final row = Units.rowOf(index);
    final col = Units.colOf(index);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(index),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? t.accent : Colors.transparent,
          border: Border(
            right: BorderSide(
              color: t.ink.withValues(alpha: col % 3 == 2 ? 1 : 0.3),
              width: col == 8 ? 0 : (col % 3 == 2 ? 2.5 : 1),
            ),
            bottom: BorderSide(
              color: t.ink.withValues(alpha: row % 3 == 2 ? 1 : 0.3),
              width: row == 8 ? 0 : (row % 3 == 2 ? 2.5 : 1),
            ),
          ),
        ),
        child: Text(
          value == 0 ? '' : '$value',
          style: BrutalType.digit(selected ? t.onAccent : t.ink, size: 16),
        ),
      ),
    );
  }
}
