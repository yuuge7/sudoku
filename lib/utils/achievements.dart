import 'package:flutter/material.dart';

import '../data/models/stats.dart';
import '../engine/difficulty.dart';

enum AchievementId { firstWin, flawless, brutal, week, hundred, speed, night }

class Achievement {
  const Achievement({
    required this.id,
    required this.icon,
    required this.unlocked,
    required this.progress,
  });

  final AchievementId id;
  final IconData icon;
  final bool unlocked;

  /// 0..1, so a locked badge can still show how close it is.
  final double progress;
}

/// Derived from the stored aggregates only — nothing extra is persisted, so
/// adding or changing a badge never needs a data migration.
///
/// Every input only ever grows, so a badge that was earned stays earned:
/// [bestDailyStreak] is the longest streak ever, not the current one.
List<Achievement> computeAchievements(StatsSummary stats, int bestDailyStreak) {
  final easyBest = stats[Difficulty.easy].bestSeconds;
  // The history covers wins from before the aggregate existed.
  final nightWin =
      stats.totalNightWins > 0 || stats.recent.any((r) => r.isNightWin);

  return [
    Achievement(
      id: AchievementId.firstWin,
      icon: Icons.flag,
      unlocked: stats.totalWon >= 1,
      progress: stats.totalWon.clamp(0, 1).toDouble(),
    ),
    Achievement(
      id: AchievementId.flawless,
      icon: Icons.verified,
      unlocked: stats.totalFlawless >= 1,
      progress: stats.totalFlawless.clamp(0, 1).toDouble(),
    ),
    Achievement(
      id: AchievementId.brutal,
      icon: Icons.whatshot,
      unlocked: stats[Difficulty.brutal].flawless >= 1,
      progress: stats[Difficulty.brutal].flawless.clamp(0, 1).toDouble(),
    ),
    Achievement(
      id: AchievementId.week,
      icon: Icons.calendar_month,
      unlocked: bestDailyStreak >= 7,
      progress: (bestDailyStreak / 7).clamp(0, 1),
    ),
    Achievement(
      id: AchievementId.hundred,
      icon: Icons.military_tech,
      unlocked: stats.totalWon >= 100,
      progress: (stats.totalWon / 100).clamp(0, 1),
    ),
    Achievement(
      id: AchievementId.speed,
      icon: Icons.bolt,
      unlocked: easyBest > 0 && easyBest < 180,
      progress: easyBest == 0 ? 0 : (180 / easyBest).clamp(0, 1),
    ),
    Achievement(
      id: AchievementId.night,
      icon: Icons.nightlight_round,
      unlocked: nightWin,
      progress: nightWin ? 1 : 0,
    ),
  ];
}
