import 'package:flutter/widgets.dart';

import '../engine/difficulty.dart';
import '../engine/technique.dart';
import '../l10n/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// `MM:SS`, or `H:MM:SS` once a game drags past the hour.
String formatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

/// Compact form for stat tiles: `12m`, `1h 04m`, `--` when there is no data.
String formatDurationShort(int seconds) {
  if (seconds <= 0) return '--';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  if (m > 0) return '${m}m';
  return '${seconds}s';
}

String difficultyLabel(BuildContext context, Difficulty difficulty) {
  final l10n = context.l10n;
  return switch (difficulty) {
    Difficulty.casual => l10n.diffCasual,
    Difficulty.easy => l10n.diffEasy,
    Difficulty.medium => l10n.diffMedium,
    Difficulty.hard => l10n.diffHard,
    Difficulty.brutal => l10n.diffBrutal,
  };
}

String techniqueLabel(BuildContext context, Technique technique) {
  final l10n = context.l10n;
  return switch (technique) {
    Technique.nakedSingle => l10n.techNakedSingle,
    Technique.hiddenSingle => l10n.techHiddenSingle,
    Technique.lockedCandidates => l10n.techLockedCandidates,
    Technique.nakedPair => l10n.techNakedPair,
    Technique.hiddenPair => l10n.techHiddenPair,
    Technique.nakedTriple => l10n.techNakedTriple,
    Technique.xWing => l10n.techXWing,
    Technique.guess => l10n.techGuess,
  };
}

String monthName(BuildContext context, int month) {
  final names = [
    context.l10n.monthJan,
    context.l10n.monthFeb,
    context.l10n.monthMar,
    context.l10n.monthApr,
    context.l10n.monthMay,
    context.l10n.monthJun,
    context.l10n.monthJul,
    context.l10n.monthAug,
    context.l10n.monthSep,
    context.l10n.monthOct,
    context.l10n.monthNov,
    context.l10n.monthDec,
  ];
  return names[month - 1];
}

List<String> weekdayInitials(BuildContext context) =>
    context.l10n.weekdayInitials.split(',');
