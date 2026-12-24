import 'package:flutter/material.dart';

import '../../data/models/app_settings.dart';
import '../../data/models/game_snapshot.dart';
import '../../engine/units.dart';
import '../../state/game_controller.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../utils/format.dart';

/// The grid.
///
/// Cells paint only their own fill; every line is drawn once by
/// [_GridPainter] on top, which is the only way to get a true 1.4px hairline
/// next to a 3px box divider without the two doubling up at the seams.
class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.snapshot,
    required this.state,
    required this.settings,
    required this.onTapCell,
  });

  final GameSnapshot snapshot;
  final GameUiState state;
  final AppSettings settings;
  final ValueChanged<int> onTapCell;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final selected = snapshot.selected;
    final selectedDigit = selected == null ? 0 : snapshot.values[selected];
    final hint = state.hint;
    final hintStep = hint == null || hint.steps.isEmpty
        ? null
        : hint.steps[state.hintStep];
    final hintFocus = <int>{
      if (hint != null) ...hintStep?.focus ?? [hint.index],
    };
    final hintUnits = <int>{
      for (final unitId in hintStep?.units ?? const <int>[])
        ...Units.all[unitId],
    };

    // Digits are sized from the cell. Scaling them again with the system font
    // size would push them out of it.
    return MediaQuery.withNoTextScaling(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth;
            final cell = (side - BrutalTokens.frame * 2) / Units.side;
            return Container(
              decoration: BoxDecoration(
                color: t.surface,
                border: Border.all(color: t.ink, width: BrutalTokens.frame),
                boxShadow: t.shadowAt(6),
              ),
              child: Stack(
                children: [
                  Column(
                    children: [
                      for (var row = 0; row < Units.side; row++)
                        Row(
                          children: [
                            for (var col = 0; col < Units.side; col++)
                              _Cell(
                                size: cell,
                                index: Units.indexOf(row, col),
                                snapshot: snapshot,
                                state: state,
                                settings: settings,
                                selected: selected,
                                selectedDigit: selectedDigit,
                                hinted: hintFocus,
                                hintUnits: hintUnits,
                                onTap: onTapCell,
                              ),
                          ],
                        ),
                    ],
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _GridPainter(color: t.ink, cell: cell),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.size,
    required this.index,
    required this.snapshot,
    required this.state,
    required this.settings,
    required this.selected,
    required this.selectedDigit,
    required this.hinted,
    required this.hintUnits,
    required this.onTap,
  });

  final double size;
  final int index;
  final GameSnapshot snapshot;
  final GameUiState state;
  final AppSettings settings;
  final int? selected;
  final int selectedDigit;
  final Set<int> hinted;

  /// The rows, columns and boxes a hint is talking about. They take the place
  /// of the usual peer shading while it is on screen.
  final Set<int> hintUnits;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final value = snapshot.values[index];
    final given = snapshot.isGiven(index);
    final isSelected = selected == index;
    final isWrong = state.wrong.contains(index);
    final isConflict = state.conflicts.contains(index);
    final isPeer = hintUnits.isNotEmpty
        ? hintUnits.contains(index)
        : settings.highlightPeers &&
              selected != null &&
              !isSelected &&
              Units.peers[selected!].contains(index);
    final isSameDigit =
        settings.highlightSameDigit &&
        value != 0 &&
        value == selectedDigit &&
        !isSelected;
    final isHinted = hinted.contains(index);
    final isFlashing = state.flash.contains(index);

    // One cell, one fill: the order here is the priority order.
    final Color background;
    if (isWrong || isConflict) {
      background = t.danger;
    } else if (isSelected) {
      background = t.accent;
    } else if (isFlashing) {
      background = t.accent.withValues(alpha: 0.55);
    } else if (isHinted) {
      background = t.support;
    } else if (isSameDigit) {
      background = t.ink.withValues(alpha: 0.22);
    } else if (isPeer) {
      background = t.ink.withValues(alpha: 0.10);
    } else {
      background = Colors.transparent;
    }

    final Color foreground;
    if (isWrong || isConflict) {
      foreground = t.onDanger;
    } else if (isSelected) {
      foreground = t.onAccent;
    } else if (isFlashing) {
      foreground = t.ink;
    } else if (isHinted) {
      foreground = t.onSupport;
    } else if (given) {
      foreground = t.ink;
    } else {
      foreground = t.info;
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: _spokenLabel(context, isWrong: isWrong, isConflict: isConflict),
      excludeSemantics: true,
      onTap: () => onTap(index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: AnimatedContainer(
          duration: Duration(milliseconds: settings.animations ? 110 : 0),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            // A selected mistake keeps the danger fill and gains a frame. Red
            // on the accent is close to invisible in some palettes.
            border: isSelected && (isWrong || isConflict)
                ? Border.all(color: t.ink, width: BrutalTokens.border)
                : null,
          ),
          child: value != 0
              ? Text(
                  '$value',
                  style: BrutalType.digit(foreground, size: size * 0.52)
                      .copyWith(
                        fontWeight: given ? FontWeight.w800 : FontWeight.w600,
                      ),
                )
              : _Notes(
                  mask: snapshot.notes[index],
                  size: size,
                  color: isSelected
                      ? t.onAccent
                      : (isHinted ? t.onSupport : t.ink),
                ),
        ),
      ),
    );
  }

  /// Everything the cell shows, in words: position, digit or pencil marks, and
  /// whether it is flagged.
  String _spokenLabel(
    BuildContext context, {
    required bool isWrong,
    required bool isConflict,
  }) {
    final l10n = context.l10n;
    final value = snapshot.values[index];
    final notes = Units.digitsOf(snapshot.notes[index]);
    return [
      Units.nameOf(index),
      if (value != 0)
        '$value'
      else if (notes.isNotEmpty)
        '${l10n.notes} ${notes.join(' ')}'
      else
        l10n.emptyCell,
      if (isWrong) l10n.hintMistakeTitle else if (isConflict) l10n.cellConflict,
    ].join(', ');
  }
}

/// Pencil marks: a 3x3 micro-grid inside the cell, in fixed positions so a 7 is
/// always bottom-left whether or not the other eight are there.
class _Notes extends StatelessWidget {
  const _Notes({required this.mask, required this.size, required this.color});

  final int mask;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (mask == 0) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.all(size * 0.06),
      child: Column(
        children: [
          for (var row = 0; row < 3; row++)
            Expanded(
              child: Row(
                children: [
                  for (var col = 0; col < 3; col++)
                    Expanded(
                      child: Center(
                        child: Text(
                          mask & Units.maskOf(row * 3 + col + 1) != 0
                              ? '${row * 3 + col + 1}'
                              : '',
                          style: BrutalType.digit(
                            color.withValues(alpha: 0.62),
                            size: size * 0.22,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.color, required this.cell});

  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final hairline = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = BrutalTokens.hairline;
    final divider = Paint()
      ..color = color
      ..strokeWidth = BrutalTokens.boxLine;

    for (var i = 1; i < Units.side; i++) {
      final offset = cell * i;
      final paint = i % 3 == 0 ? divider : hairline;
      canvas.drawLine(Offset(offset, 0), Offset(offset, size.height), paint);
      canvas.drawLine(Offset(0, offset), Offset(size.width, offset), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.color != color || old.cell != cell;
}
