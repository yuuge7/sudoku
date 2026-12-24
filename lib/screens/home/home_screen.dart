import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/daily_entry.dart';
import '../../engine/difficulty.dart';
import '../../engine/generator.dart';
import '../../state/game_controller.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';
import '../custom/custom_screen.dart';
import '../daily/daily_screen.dart';
import '../game/game_screen.dart';
import '../game/replace_saved.dart';
import '../history/history_screen.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.brutal;
    final l10n = context.l10n;
    final saved = ref.watch(savedSnapshotProvider);
    final animations = ref.watch(settingsProvider).animations;
    final today = ref.watch(todayProvider);
    final dailySolved = ref
        .watch(dailyProvider)
        .containsKey(DailyEntry.keyFor(today));

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Masthead(
                onSettings: () => _push(context, const SettingsScreen()),
                onStats: () => _push(context, const StatsScreen()),
              ),
              const SizedBox(height: 28),
              if (saved != null) ...[
                _ContinueCard(
                  difficulty: difficultyLabel(context, saved.difficulty),
                  elapsed: formatDuration(saved.elapsedSeconds),
                  progress: saved.progress,
                  isDaily: saved.isDaily,
                  animate: animations,
                  onTap: () {
                    ref.read(gameProvider.notifier).resumeSaved();
                    _push(context, const GameScreen());
                  },
                ),
                const SizedBox(height: 24),
              ],
              BrutalSectionTitle(l10n.tapToStart),
              const SizedBox(height: 4),
              ...Difficulty.values.map(
                (difficulty) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _DifficultyRow(
                    difficulty: difficulty,
                    onTap: () async {
                      if (!await confirmReplaceSaved(context, ref)) return;
                      if (!context.mounted) return;
                      ref.read(gameProvider.notifier).startNew(difficulty);
                      _push(context, const GameScreen());
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              BrutalSectionTitle(l10n.dailyChallenge),
              _DailyTile(
                date: today,
                solved: dailySolved,
                streak: ref.read(dailyProvider.notifier).streak,
                onTap: () => _push(context, const DailyScreen()),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: BrutalButton(
                      label: l10n.custom,
                      icon: Icons.grid_on,
                      expand: true,
                      onTap: () => _push(context, const CustomScreen()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BrutalButton(
                      label: l10n.history,
                      icon: Icons.calendar_view_month,
                      expand: true,
                      color: t.support,
                      onTap: () => _push(context, const HistoryScreen()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead({required this.onSettings, required this.onStats});

  final VoidCallback onSettings;
  final VoidCallback onStats;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.appName,
                    style: BrutalType.wordmark(t.ink, size: 52),
                  ),
                  const SizedBox(height: 8),
                  Container(height: 6, width: 120, color: t.accent),
                  const SizedBox(height: 10),
                  Text(
                    context.l10n.tagline,
                    style: BrutalType.label(
                      t.ink.withValues(alpha: 0.55),
                      size: 10,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                BrutalPressable(
                  onTap: onSettings,
                  padding: const EdgeInsets.all(10),
                  semanticLabel: context.l10n.settings,
                  child: Icon(Icons.tune, size: 20, color: t.ink),
                ),
                const SizedBox(height: 10),
                BrutalPressable(
                  onTap: onStats,
                  padding: const EdgeInsets.all(10),
                  semanticLabel: context.l10n.stats,
                  child: Icon(Icons.leaderboard, size: 20, color: t.ink),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.difficulty,
    required this.elapsed,
    required this.progress,
    required this.isDaily,
    required this.animate,
    required this.onTap,
  });

  final String difficulty;
  final String elapsed;
  final double progress;
  final bool isDaily;
  final bool animate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final card = BrutalPressable(
      onTap: onTap,
      color: t.accent,
      offset: 6,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.continueGame,
                  style: BrutalType.title(t.onAccent, size: 26),
                ),
              ),
              Icon(Icons.play_arrow, size: 30, color: t.onAccent),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              BrutalChip(label: difficulty, dense: true, textColor: t.onAccent),
              const SizedBox(width: 8),
              BrutalChip(
                label: elapsed,
                dense: true,
                icon: Icons.schedule,
                textColor: t.onAccent,
              ),
              if (isDaily) ...[
                const SizedBox(width: 8),
                BrutalChip(
                  label: context.l10n.dailyTag,
                  dense: true,
                  textColor: t.onAccent,
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          BrutalMeter(value: progress, segments: 16, color: t.onAccent),
        ],
      ),
    );

    return animate
        ? card.animate().fadeIn(duration: 220.ms).slideY(begin: 0.06, end: 0)
        : card;
  }
}

class _DifficultyRow extends StatelessWidget {
  const _DifficultyRow({required this.difficulty, required this.onTap});

  final Difficulty difficulty;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final index = Difficulty.values.indexOf(difficulty);
    return BrutalPressable(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '0${index + 1}',
              style: BrutalType.digit(t.ink.withValues(alpha: 0.35), size: 18),
            ),
          ),
          Expanded(
            child: Text(
              difficultyLabel(context, difficulty),
              style: BrutalType.title(t.ink, size: 20),
            ),
          ),
          // Five ticks, filled to this tier: difficulty at a glance.
          Row(
            children: List.generate(
              Difficulty.values.length,
              (i) => Container(
                margin: const EdgeInsets.only(left: 4),
                width: 8,
                height: 18,
                decoration: BoxDecoration(
                  color: i <= index ? t.accent : Colors.transparent,
                  border: Border.all(color: t.ink, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyTile extends StatelessWidget {
  const _DailyTile({
    required this.date,
    required this.solved,
    required this.streak,
    required this.onTap,
  });

  final DateTime date;
  final bool solved;
  final int streak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final difficulty = Generator.dailyDifficulty(date);
    final onColor = solved ? t.onSupport : t.ink;
    return BrutalPressable(
      onTap: onTap,
      color: solved ? t.support : t.surface,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: solved ? t.accent : t.paper,
              border: Border.all(color: t.ink, width: BrutalTokens.border),
            ),
            child: Text(
              '${date.day}',
              style: BrutalType.number(solved ? t.onAccent : t.ink, size: 26),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  solved ? context.l10n.todayDone : context.l10n.todayPending,
                  style: BrutalType.label(onColor, size: 11),
                ),
                const SizedBox(height: 6),
                Text(
                  '${monthName(context, date.month)} · '
                  '${difficultyLabel(context, difficulty)}',
                  style: BrutalType.body(
                    onColor.withValues(alpha: 0.7),
                    size: 12,
                  ),
                ),
              ],
            ),
          ),
          if (streak > 0)
            BrutalChip(
              label: '$streak',
              icon: Icons.local_fire_department,
              color: t.danger,
            ),
        ],
      ),
    );
  }
}
