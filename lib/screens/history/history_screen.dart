import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/day_activity.dart';
import '../../engine/difficulty.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';

/// A year of play at a glance, plus the same date in every earlier year.
///
/// The heatmap is one column per week and one row per weekday, the shape
/// everybody already knows from contribution graphs. Tapping a square selects
/// that day; the panels underneath answer "what did I do then?" and "what was I
/// doing a year ago today?".
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.initialDate});

  final DateTime? initialDate;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const double _cell = 15;
  static const double _gap = 3;

  late DateTime _selected;
  late int _year;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final DateTime now = widget.initialDate ?? ref.read(todayProvider);
    _selected = DateTime(now.year, now.month, now.day);
    _year = _selected.year;
    // Land on the current part of the year rather than the 1st of January.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToSelected() {
    if (!_scroll.hasClients) return;
    final week = _weekIndex(_selected);
    final target = (week * (_cell + _gap)) - 120;
    _scroll.jumpTo(target.clamp(0, _scroll.position.maxScrollExtent));
  }

  /// Column index of a date inside its year's grid. Weeks start on Monday.
  ///
  /// Counted in UTC, where every day has 24 hours. In local time the whole
  /// summer is an hour short and `inDays` rounds it down to the day before.
  static int _weekIndex(DateTime date) {
    final firstOfYear = DateTime.utc(date.year);
    final leading = firstOfYear.weekday - 1;
    final day = DateTime.utc(date.year, date.month, date.day);
    return (day.difference(firstOfYear).inDays + leading) ~/ 7;
  }

  void _shiftYear(int delta) {
    final next = _year + delta;
    final today = ref.read(todayProvider);
    if (next > today.year) return;
    setState(() {
      _year = next;
      // Keep the same month and day when jumping years, clamped for February.
      final day = _selected.day;
      final lastDay = DateTime(next, _selected.month + 1, 0).day;
      final moved = DateTime(next, _selected.month, day.clamp(1, lastDay));
      _selected = moved.isAfter(today) ? today : moved;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;
    final activity = ref.watch(activityProvider);
    final today = ref.watch(todayProvider);

    final yearDays = activity.entries
        .where((e) => e.key.startsWith('$_year-'))
        .map((e) => e.value)
        .toList();
    final activeDays = yearDays.where((d) => !d.isEmpty).length;
    final games = yearDays.fold<int>(0, (sum, d) => sum + d.games);
    final seconds = yearDays.fold<int>(0, (sum, d) => sum + d.seconds);

    final selectedKey = DayActivity.keyFor(_selected);
    final selectedDay =
        activity[selectedKey] ?? DayActivity(dayKey: selectedKey);
    final earlierYears = DayActivity.onThisDay(activity.values, _selected);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            BrutalTopBar(
              title: l10n.history,
              onBack: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                BrutalPressable(
                  onTap: () => _shiftYear(-1),
                  semanticLabel: MaterialLocalizations.of(context)
                      .previousPageTooltip,
                  padding: const EdgeInsets.all(8),
                  offset: 3,
                  child: Icon(Icons.chevron_left, size: 20, color: t.ink),
                ),
                Expanded(
                  child: Text(
                    '$_year',
                    textAlign: TextAlign.center,
                    style: BrutalType.number(t.ink, size: 30),
                  ),
                ),
                BrutalPressable(
                  onTap: () => _shiftYear(1),
                  semanticLabel: MaterialLocalizations.of(context)
                      .nextPageTooltip,
                  enabled: _year < today.year,
                  padding: const EdgeInsets.all(8),
                  offset: 3,
                  child: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: _year < today.year
                        ? t.ink
                        : t.ink.withValues(alpha: 0.3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _Tile(
                    label: l10n.activeDays,
                    value: '$activeDays',
                    color: t.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Tile(label: l10n.gamesPlayed, value: '$games'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Tile(
                    label: l10n.totalTime,
                    value: formatDurationShort(seconds),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            _Heatmap(
              year: _year,
              activity: activity,
              selected: _selected,
              today: today,
              controller: _scroll,
              cell: _cell,
              gap: _gap,
              onPick: (date) => setState(() => _selected = date),
            ),
            const SizedBox(height: 10),
            _Legend(),

            const SizedBox(height: 26),
            BrutalSectionTitle(_dayTitle(context, _selected, today)),
            _DayDetail(day: selectedDay),

            const SizedBox(height: 26),
            BrutalSectionTitle(l10n.onThisDay),
            if (earlierYears.isEmpty)
              BrutalSurface(
                offset: 0,
                padding: const EdgeInsets.all(18),
                child: Text(
                  l10n.onThisDayEmpty,
                  style: BrutalType.label(
                    t.ink.withValues(alpha: 0.55),
                    size: 10,
                  ),
                ),
              )
            else
              for (final day in earlierYears)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _EarlierYearRow(
                    day: day,
                    onTap: () {
                      final date = DayActivity.parseKey(day.dayKey);
                      setState(() {
                        _year = date.year;
                        _selected = date;
                      });
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _scrollToSelected(),
                      );
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }

  String _dayTitle(BuildContext context, DateTime date, DateTime today) {
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final label = '${monthName(context, date.month)} ${date.day}, ${date.year}';
    return isToday ? '${context.l10n.today} · $label' : label;
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({
    required this.year,
    required this.activity,
    required this.selected,
    required this.today,
    required this.controller,
    required this.cell,
    required this.gap,
    required this.onPick,
  });

  final int year;
  final Map<String, DayActivity> activity;
  final DateTime selected;
  final DateTime today;
  final ScrollController controller;
  final double cell;
  final double gap;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final firstOfYear = DateTime.utc(year);
    final leading = firstOfYear.weekday - 1;
    final daysInYear = DateTime.utc(year + 1).difference(firstOfYear).inDays;
    final weeks = ((daysInYear + leading) / 7).ceil();
    final initials = weekdayInitials(context);

    return BrutalSurface(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weekday gutter, aligned with the month strip above the grid.
          Padding(
            padding: const EdgeInsets.only(top: 20, right: 6),
            child: Column(
              children: [
                for (var i = 0; i < 7; i++)
                  SizedBox(
                    height: cell + gap,
                    width: 14,
                    child: i.isOdd
                        ? Text(
                            initials[i],
                            style: BrutalType.label(
                              t.ink.withValues(alpha: 0.4),
                              size: 8,
                            ),
                          )
                        : null,
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: controller,
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 20,
                    width: weeks * (cell + gap),
                    child: Stack(
                      children: [
                        for (var month = 1; month <= 12; month++)
                          Positioned(
                            left:
                                _HistoryScreenState._weekIndex(
                                  DateTime(year, month),
                                ) *
                                (cell + gap),
                            child: Text(
                              monthName(context, month).substring(0, 3),
                              style: BrutalType.label(
                                t.ink.withValues(alpha: 0.5),
                                size: 8,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var week = 0; week < weeks; week++)
                        Column(
                          children: [
                            for (var weekday = 0; weekday < 7; weekday++)
                              _Square(
                                date: _dateAt(week, weekday, leading),
                                year: year,
                                today: today,
                                selected: selected,
                                activity: activity,
                                size: cell,
                                gap: gap,
                                onPick: onPick,
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  DateTime? _dateAt(int week, int weekday, int leading) {
    final dayOfYear = week * 7 + weekday - leading;
    if (dayOfYear < 0) return null;
    final date = DateTime(year, 1, dayOfYear + 1);
    return date.year == year ? date : null;
  }
}

class _Square extends StatelessWidget {
  const _Square({
    required this.date,
    required this.year,
    required this.today,
    required this.selected,
    required this.activity,
    required this.size,
    required this.gap,
    required this.onPick,
  });

  final DateTime? date;
  final int year;
  final DateTime today;
  final DateTime selected;
  final Map<String, DayActivity> activity;
  final double size;
  final double gap;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    if (date == null) {
      return SizedBox(width: size + gap, height: size + gap);
    }

    final day = activity[DayActivity.keyFor(date!)];
    final intensity = day?.intensity ?? 0;
    final isToday = _sameDay(date!, today);
    final isSelected = _sameDay(date!, selected);
    final future = date!.isAfter(DateTime(today.year, today.month, today.day));

    // Four steps of the accent, so "a lot" reads instantly without a legend.
    final fill = switch (intensity) {
      0 => Colors.transparent,
      1 => t.accent.withValues(alpha: 0.28),
      2 => t.accent.withValues(alpha: 0.52),
      3 => t.accent.withValues(alpha: 0.76),
      _ => t.accent,
    };

    // The gesture wraps the padding, not the square: a 3px gap between 15px
    // targets is otherwise a dead zone that eats a third of the taps.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: future ? null : () => onPick(date!),
      child: Padding(
        padding: EdgeInsets.only(right: gap, bottom: gap),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(
              color: isSelected
                  ? t.ink
                  : t.ink.withValues(alpha: future ? 0.12 : 0.3),
              width: isSelected ? 2.5 : 1,
            ),
          ),
          child: isToday && !isSelected
              ? Center(child: Container(width: 4, height: 4, color: t.danger))
              : null,
        ),
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          context.l10n.less,
          style: BrutalType.label(t.ink.withValues(alpha: 0.45), size: 8),
        ),
        const SizedBox(width: 6),
        for (final alpha in [0.0, 0.28, 0.52, 0.76, 1.0])
          Container(
            margin: const EdgeInsets.only(right: 3),
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: alpha == 0
                  ? Colors.transparent
                  : t.accent.withValues(alpha: alpha),
              border: Border.all(color: t.ink.withValues(alpha: 0.3)),
            ),
          ),
        const SizedBox(width: 3),
        Text(
          context.l10n.more,
          style: BrutalType.label(t.ink.withValues(alpha: 0.45), size: 8),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final onColor = t.on(color);
    return BrutalSurface(
      color: color,
      offset: 3,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: BrutalType.number(onColor, size: 24),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrutalType.label(onColor.withValues(alpha: 0.7), size: 8),
          ),
        ],
      ),
    );
  }
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({required this.day});

  final DayActivity day;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;

    if (day.isEmpty) {
      return BrutalSurface(
        offset: 0,
        padding: const EdgeInsets.all(18),
        child: Text(
          l10n.nothingPlayed,
          style: BrutalType.label(t.ink.withValues(alpha: 0.55), size: 10),
        ),
      );
    }

    return BrutalSurface(
      offset: 3,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Stat(label: l10n.gamesPlayed, value: '${day.games}'),
              _Stat(label: l10n.won, value: '${day.wins}'),
              _Stat(
                label: l10n.bestTime,
                value: formatDurationShort(day.bestSeconds),
              ),
              _Stat(
                label: l10n.totalTime,
                value: formatDurationShort(day.seconds),
              ),
            ],
          ),
          if (day.dailyDone || day.flawless > 0) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (day.dailyDone)
                  BrutalChip(
                    label: l10n.dailyDoneTag,
                    dense: true,
                    color: t.support,
                  ),
                if (day.flawless > 0)
                  BrutalChip(
                    label: '${l10n.flawlessTag} ×${day.flawless}',
                    dense: true,
                    color: t.accent,
                  ),
              ],
            ),
          ],
          if (day.winsByDifficulty.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in day.winsByDifficulty.entries)
                  BrutalChip(
                    label:
                        '${difficultyLabel(context, Difficulty.fromId(entry.key))}'
                        ' ×${entry.value}',
                    dense: true,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: BrutalType.digit(t.ink, size: 15)),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrutalType.label(t.ink.withValues(alpha: 0.5), size: 8),
          ),
        ],
      ),
    );
  }
}

class _EarlierYearRow extends StatelessWidget {
  const _EarlierYearRow({required this.day, required this.onTap});

  final DayActivity day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final date = DayActivity.parseKey(day.dayKey);
    return BrutalPressable(
      onTap: onTap,
      offset: 3,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.accent,
              border: Border.all(color: t.ink, width: BrutalTokens.border),
            ),
            child: Text(
              '${date.year}',
              style: BrutalType.digit(t.onAccent, size: 15),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${day.wins}/${day.games} · '
                  '${formatDurationShort(day.seconds)}',
                  style: BrutalType.label(t.ink, size: 11),
                ),
                const SizedBox(height: 5),
                Text(
                  day.bestSeconds > 0
                      ? '${context.l10n.bestTime} '
                            '${formatDurationShort(day.bestSeconds)}'
                      : (day.games > 0
                            ? context.l10n.lost
                            : context.l10n.dailyDoneTag),
                  style: BrutalType.body(
                    t.ink.withValues(alpha: 0.65),
                    size: 12,
                  ),
                ),
              ],
            ),
          ),
          if (day.dailyDone)
            Icon(Icons.local_fire_department, size: 18, color: t.danger),
        ],
      ),
    );
  }
}
