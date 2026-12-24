import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/stats.dart';
import '../../engine/difficulty.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/achievements.dart';
import '../../utils/format.dart';
import '../history/history_screen.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.brutal;
    final l10n = context.l10n;
    final stats = ref.watch(statsProvider);
    final daily = ref.read(dailyProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrutalTopBar(
                title: l10n.stats,
                onBack: () => Navigator.of(context).pop(),
                action: BrutalPressable(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HistoryScreen(),
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                  offset: 3,
                  semanticLabel: l10n.history,
                  child: Icon(
                    Icons.calendar_view_month,
                    size: 20,
                    color: t.ink,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (stats.isEmpty)
                BrutalSurface(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.noData,
                    textAlign: TextAlign.center,
                    style: BrutalType.label(t.ink, size: 11),
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: _BigStat(
                        label: l10n.won,
                        value: '${stats.totalWon}',
                        color: t.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _BigStat(
                        label: l10n.totalTime,
                        value: formatDurationShort(stats.totalSeconds),
                        color: t.support,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _BigStat(
                        label: l10n.perfectGames,
                        value: '${stats.totalFlawless}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _BigStat(
                        label: l10n.dailyStreak,
                        value: '${daily.streak}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                BrutalSectionTitle(l10n.played),
                for (final difficulty in Difficulty.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _DifficultyCard(
                      difficulty: difficulty,
                      stats: stats[difficulty],
                    ),
                  ),
                const SizedBox(height: 16),
                BrutalSectionTitle(l10n.history),
                _HistoryStrip(results: stats.recent),
              ],
              const SizedBox(height: 26),
              BrutalSectionTitle(l10n.achievements),
              _AchievementGrid(
                achievements: computeAchievements(stats, daily.bestStreak),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final onColor = t.on(color);
    return BrutalSurface(
      color: color,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: BrutalType.number(onColor, size: 34)),
          const SizedBox(height: 6),
          Text(
            label,
            style: BrutalType.label(onColor.withValues(alpha: 0.7), size: 9),
          ),
        ],
      ),
    );
  }
}

class _DifficultyCard extends StatelessWidget {
  const _DifficultyCard({required this.difficulty, required this.stats});

  final Difficulty difficulty;
  final DifficultyStats stats;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;
    return BrutalSurface(
      offset: 3,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  difficultyLabel(context, difficulty),
                  style: BrutalType.title(t.ink, size: 17),
                ),
              ),
              Text(
                '${(stats.winRate * 100).round()}%',
                style: BrutalType.number(
                  stats.hasWins ? t.ink : t.ink.withValues(alpha: 0.3),
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          BrutalMeter(value: stats.winRate, segments: 20),
          const SizedBox(height: 12),
          Row(
            children: [
              _MiniStat(label: l10n.played, value: '${stats.played}'),
              _MiniStat(
                label: l10n.bestTime,
                value: formatDurationShort(stats.bestSeconds),
              ),
              _MiniStat(
                label: l10n.avgTime,
                value: formatDurationShort(stats.averageSeconds),
              ),
              _MiniStat(label: l10n.bestStreak, value: '${stats.bestStreak}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: BrutalType.digit(t.ink, size: 14)),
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

/// Last games as a bar chart: height is time, fill is win or loss. Compact
/// enough to sit under the tiles without needing its own screen.
class _HistoryStrip extends StatelessWidget {
  const _HistoryStrip({required this.results});

  final List<GameResult> results;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    if (results.isEmpty) return const SizedBox.shrink();

    final shown = results.take(24).toList().reversed.toList();
    final longest = shown.fold<int>(1, (m, r) => r.seconds > m ? r.seconds : m);

    return BrutalSurface(
      offset: 3,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: SizedBox(
        height: 90,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final result in shown)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Container(
                    height: 12 + 66 * (result.seconds / longest),
                    decoration: BoxDecoration(
                      color: result.won
                          ? (result.flawless ? t.accent : t.support)
                          : t.danger,
                      border: Border.all(color: t.ink, width: 1.5),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AchievementGrid extends StatelessWidget {
  const _AchievementGrid({required this.achievements});

  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final achievement in achievements)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AchievementRow(achievement: achievement),
          ),
      ],
    );
  }
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;
    final (title, body) = switch (achievement.id) {
      AchievementId.firstWin => (l10n.achFirstWin, l10n.achFirstWinBody),
      AchievementId.flawless => (l10n.achFlawless, l10n.achFlawlessBody),
      AchievementId.brutal => (l10n.achBrutal, l10n.achBrutalBody),
      AchievementId.week => (l10n.achWeek, l10n.achWeekBody),
      AchievementId.hundred => (l10n.achHundred, l10n.achHundredBody),
      AchievementId.speed => (l10n.achSpeed, l10n.achSpeedBody),
      AchievementId.night => (l10n.achNight, l10n.achNightBody),
    };
    final unlocked = achievement.unlocked;

    return BrutalSurface(
      offset: unlocked ? 3 : 0,
      color: unlocked ? t.surface : Color.alphaBlend(t.muted, t.paper),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: unlocked ? t.accent : Colors.transparent,
              border: Border.all(color: t.ink, width: BrutalTokens.border),
            ),
            child: Icon(
              unlocked ? achievement.icon : Icons.lock_outline,
              size: 22,
              color: unlocked ? t.onAccent : t.ink.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BrutalType.label(
                    unlocked ? t.ink : t.ink.withValues(alpha: 0.5),
                    size: 11,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  body,
                  style: BrutalType.body(
                    t.ink.withValues(alpha: unlocked ? 0.7 : 0.4),
                    size: 12,
                  ),
                ),
                if (!unlocked && achievement.progress > 0) ...[
                  const SizedBox(height: 8),
                  BrutalMeter(
                    value: achievement.progress,
                    segments: 12,
                    height: 8,
                    color: t.support,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
