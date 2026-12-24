import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';

/// Asks before a new game takes the only save slot. True means go ahead, which
/// is also the answer when there is nothing in the slot worth keeping.
Future<bool> confirmReplaceSaved(BuildContext context, WidgetRef ref) async {
  final saved = ref.read(savedSnapshotProvider);
  if (saved == null || !saved.isStarted) return true;

  final l10n = context.l10n;
  final replace = await showBrutalDialog<bool>(
    context: context,
    title: l10n.replaceTitle,
    body: l10n.replaceBody(
      difficultyLabel(context, saved.difficulty),
      formatDuration(saved.elapsedSeconds),
    ),
    actions: [
      Builder(
        builder: (context) => BrutalButton(
          label: l10n.replaceConfirm,
          expand: true,
          color: context.brutal.danger,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ),
      Builder(
        builder: (context) => BrutalButton(
          label: l10n.cancel,
          expand: true,
          onTap: () => Navigator.of(context).pop(false),
        ),
      ),
    ],
  );
  return replace ?? false;
}
