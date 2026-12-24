import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/daily_entry.dart';
import '../../engine/generator.dart';
import '../../state/game_controller.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';
import '../game/game_screen.dart';
import '../game/replace_saved.dart';

/// Calendar of daily puzzles. Past days stay playable — a missed day is a gap
/// in the grid you can go back and fill, which is far better than a dead link.
class DailyScreen extends ConsumerStatefulWidget {
  const DailyScreen({super.key});

  @override
  ConsumerState<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends ConsumerState<DailyScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = ref.read(todayProvider);
    _month = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = ref.read(todayProvider);
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _month = next);
  }

  Future<void> _play(DateTime date) async {
    if (!await confirmReplaceSaved(context, ref) || !mounted) return;
    ref.read(gameProvider.notifier).startDaily(date);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;
    final entries = ref.watch(dailyProvider);
    final streak = ref.read(dailyProvider.notifier).streak;
    final today = ref.watch(todayProvider);
    final todayKey = DailyEntry.keyFor(today);
    final solvedToday = entries.containsKey(todayKey);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrutalTopBar(
                title: l10n.dailyChallenge,
                onBack: () => Navigator.of(context).pop(),
                action: streak > 0
                    ? BrutalChip(
                        label: '$streak',
                        icon: Icons.local_fire_department,
                        color: t.danger,
                      )
                    : null,
              ),
              const SizedBox(height: 20),
              BrutalSurface(
                color: solvedToday ? t.accent : t.surface,
                offset: 6,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      solvedToday ? l10n.todayDone : l10n.todayPending,
                      style: BrutalType.title(
                        solvedToday ? t.onAccent : t.ink,
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${monthName(context, today.month)} ${today.day} · '
                      '${difficultyLabel(context, Generator.dailyDifficulty(today))}',
                      style: BrutalType.label(
                        (solvedToday ? t.onAccent : t.ink).withValues(
                          alpha: 0.7,
                        ),
                        size: 10,
                      ),
                    ),
                    const SizedBox(height: 16),
                    BrutalButton(
                      label: solvedToday ? l10n.playAgain : l10n.playToday,
                      icon: Icons.play_arrow,
                      expand: true,
                      color: solvedToday ? t.surface : t.accent,
                      onTap: () => _play(today),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  BrutalPressable(
                    onTap: () => _shiftMonth(-1),
                    semanticLabel: MaterialLocalizations.of(context)
                        .previousMonthTooltip,
                    padding: const EdgeInsets.all(8),
                    offset: 3,
                    child: Icon(Icons.chevron_left, size: 20, color: t.ink),
                  ),
                  Expanded(
                    child: Text(
                      '${monthName(context, _month.month)} ${_month.year}',
                      textAlign: TextAlign.center,
                      style: BrutalType.label(t.ink, size: 12),
                    ),
                  ),
                  BrutalPressable(
                    onTap: () => _shiftMonth(1),
                    semanticLabel: MaterialLocalizations.of(context)
                        .nextMonthTooltip,
                    padding: const EdgeInsets.all(8),
                    offset: 3,
                    child: Icon(Icons.chevron_right, size: 20, color: t.ink),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _MonthGrid(
                month: _month,
                today: today,
                entries: entries,
                onPick: _play,
              ),
              const SizedBox(height: 20),
              Text(
                l10n.daysSolved(entries.length),
                textAlign: TextAlign.center,
                style: BrutalType.label(
                  t.ink.withValues(alpha: 0.55),
                  size: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.entries,
    required this.onPick,
  });

  final DateTime month;
  final DateTime today;
  final Map<String, DailyEntry> entries;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Monday-first grid: weekday 1 (Monday) must land in column 0.
    final leading = first.weekday - 1;
    final initials = weekdayInitials(context);

    return BrutalSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              for (final initial in initials)
                Expanded(
                  child: Text(
                    initial,
                    textAlign: TextAlign.center,
                    style: BrutalType.label(
                      t.ink.withValues(alpha: 0.45),
                      size: 9,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leading + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (context, index) {
              if (index < leading) return const SizedBox.shrink();
              final day = index - leading + 1;
              final date = DateTime(month.year, month.month, day);
              final key = DailyEntry.keyFor(date);
              final entry = entries[key];
              final isToday = DailyEntry.keyFor(today) == key;
              final isFuture = date.isAfter(today);
              final fill = entry == null
                  ? null
                  : (entry.flawless ? t.accent : t.support);

              return GestureDetector(
                onTap: isFuture ? null : () => onPick(date),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fill ?? Colors.transparent,
                    border: Border.all(
                      color: isFuture ? t.ink.withValues(alpha: 0.25) : t.ink,
                      width: isToday ? 3 : 1.5,
                    ),
                  ),
                  child: Text(
                    '$day',
                    style: BrutalType.digit(
                      isFuture ? t.ink.withValues(alpha: 0.25) : t.on(fill),
                      size: 13,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
