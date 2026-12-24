import 'package:flutter/material.dart';

import '../../data/models/game_snapshot.dart';
import '../../engine/units.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';

/// Digit entry.
///
/// A tap writes the digit (or a pencil mark in notes mode); a long press always
/// writes a pencil mark, so you can jot one down without leaving the mode you
/// are in.
class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.snapshot,
    required this.notesMode,
    required this.showRemaining,
    required this.onDigit,
    required this.onNote,
  });

  final GameSnapshot snapshot;
  final bool notesMode;
  final bool showRemaining;
  final ValueChanged<int> onDigit;
  final ValueChanged<int> onNote;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Row(
      children: [
        for (var digit = 1; digit <= Units.side; digit++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: digit == Units.side ? 0 : 6),
              child: _DigitKey(
                digit: digit,
                remaining: snapshot.remainingFor(digit),
                notesMode: notesMode,
                showRemaining: showRemaining,
                onTap: () => onDigit(digit),
                onLongPress: () => onNote(digit),
                accent: notesMode ? t.support : t.surface,
              ),
            ),
          ),
      ],
    );
  }
}

class _DigitKey extends StatelessWidget {
  const _DigitKey({
    required this.digit,
    required this.remaining,
    required this.notesMode,
    required this.showRemaining,
    required this.onTap,
    required this.onLongPress,
    required this.accent,
  });

  final int digit;
  final int remaining;
  final bool notesMode;
  final bool showRemaining;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final exhausted = remaining <= 0;
    // An exhausted key is drawn disabled, on a neutral fill.
    final fg = exhausted ? t.ink : t.on(accent);
    return BrutalPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      enabled: !exhausted,
      color: accent,
      offset: 3,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Nine keys share the width, so a large system font has to give way.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$digit',
              style: BrutalType.number(
                fg.withValues(alpha: exhausted ? 0.25 : 1),
                size: 24,
              ),
            ),
          ),
          if (showRemaining) ...[
            const SizedBox(height: 3),
            Text(
              exhausted ? '·' : '$remaining',
              style: BrutalType.digit(
                fg.withValues(alpha: exhausted ? 0.25 : 0.5),
                size: 9,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Undo / redo / erase / notes / hint.
class GameToolbar extends StatelessWidget {
  const GameToolbar({
    super.key,
    required this.canUndo,
    required this.canRedo,
    required this.notesMode,
    required this.hintsLeft,
    required this.canHint,
    required this.showFill,
    required this.onUndo,
    required this.onRedo,
    required this.onErase,
    required this.onNotes,
    required this.onHint,
    required this.onFill,
  });

  final bool canUndo;
  final bool canRedo;
  final bool notesMode;
  final int hintsLeft;

  /// Also true with none left, while the last one can still be reopened.
  final bool canHint;

  /// Whether to show the one-tap "fill every candidate" key.
  final bool showFill;

  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onErase;
  final VoidCallback onNotes;
  final VoidCallback onHint;
  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = <Widget>[
      Expanded(
        child: BrutalIconButton(
          icon: Icons.undo,
          label: l10n.undo,
          enabled: canUndo,
          onTap: onUndo,
        ),
      ),
      Expanded(
        child: BrutalIconButton(
          icon: Icons.redo,
          label: l10n.redo,
          enabled: canRedo,
          onTap: onRedo,
        ),
      ),
      Expanded(
        child: BrutalIconButton(
          icon: Icons.backspace_outlined,
          label: l10n.erase,
          onTap: onErase,
        ),
      ),
      Expanded(
        child: BrutalIconButton(
          icon: Icons.edit_outlined,
          label: l10n.notes,
          active: notesMode,
          onTap: onNotes,
        ),
      ),
      if (showFill)
        Expanded(
          child: BrutalIconButton(
            icon: Icons.grid_view,
            label: l10n.fillNotes,
            onTap: onFill,
          ),
        ),
      Expanded(
        child: BrutalIconButton(
          icon: Icons.lightbulb_outline,
          label: l10n.hint,
          enabled: canHint,
          badge: '$hintsLeft',
          onTap: onHint,
        ),
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          items[i],
          if (i != items.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}
