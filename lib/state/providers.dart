import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/app_settings.dart';
import '../data/backup.dart';
import '../data/models/daily_entry.dart';
import '../data/models/day_activity.dart';
import '../data/models/game_snapshot.dart';
import '../data/models/stats.dart';
import '../data/repositories/activity_repository.dart';
import '../data/repositories/daily_repository.dart';
import '../data/repositories/game_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/stats_repository.dart';

final gameRepositoryProvider = Provider((ref) => GameRepository());
final statsRepositoryProvider = Provider((ref) => StatsRepository());
final dailyRepositoryProvider = Provider((ref) => DailyRepository());
final settingsRepositoryProvider = Provider((ref) => SettingsRepository());
final activityRepositoryProvider = Provider((ref) => ActivityRepository());
final backupServiceProvider = Provider((ref) => BackupService());

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(settingsRepositoryProvider).load();

  void _write(AppSettings next) {
    state = next;
    ref.read(settingsRepositoryProvider).save(next);
  }

  void update(AppSettings Function(AppSettings) change) =>
      _write(change(state));

  /// Re-reads from storage. Called after an import replaces the settings box.
  void refresh() => state = ref.read(settingsRepositoryProvider).load();

  /// Feedback helpers live here so every screen honours the two toggles without
  /// repeating the check.
  void tapFeedback() {
    if (state.haptics) HapticFeedback.selectionClick();
    if (state.sound) SystemSound.play(SystemSoundType.click);
  }

  void errorFeedback() {
    if (state.haptics) HapticFeedback.heavyImpact();
    if (state.sound) SystemSound.play(SystemSoundType.alert);
  }

  void successFeedback() {
    if (state.haptics) HapticFeedback.mediumImpact();
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class StatsController extends Notifier<StatsSummary> {
  @override
  StatsSummary build() => ref.read(statsRepositoryProvider).load();

  Future<void> record(GameResult result) async {
    state = await ref.read(statsRepositoryProvider).record(result);
  }

  void refresh() => state = ref.read(statsRepositoryProvider).load();

  Future<void> reset() async {
    await ref.read(statsRepositoryProvider).reset();
    state = ref.read(statsRepositoryProvider).load();
  }
}

final statsProvider = NotifierProvider<StatsController, StatsSummary>(
  StatsController.new,
);

class DailyController extends Notifier<Map<String, DailyEntry>> {
  @override
  Map<String, DailyEntry> build() => ref.read(dailyRepositoryProvider).load();

  Future<void> record(DailyEntry entry) async {
    await ref.read(dailyRepositoryProvider).record(entry);
    state = ref.read(dailyRepositoryProvider).load();
  }

  void refresh() => state = ref.read(dailyRepositoryProvider).load();

  bool isSolved(DateTime date) => state.containsKey(DailyEntry.keyFor(date));

  int get streak => ref.read(dailyRepositoryProvider).streak(DateTime.now());

  Future<void> reset() async {
    await ref.read(dailyRepositoryProvider).reset();
    state = ref.read(dailyRepositoryProvider).load();
  }
}

final dailyProvider =
    NotifierProvider<DailyController, Map<String, DailyEntry>>(
      DailyController.new,
    );

/// Every day the player has finished a game on, keyed `yyyy-MM-dd`.
class ActivityController extends Notifier<Map<String, DayActivity>> {
  @override
  Map<String, DayActivity> build() =>
      ref.read(activityRepositoryProvider).load();

  Future<void> record(GameResult result) async {
    await ref.read(activityRepositoryProvider).record(result);
    state = ref.read(activityRepositoryProvider).load();
  }

  /// Re-reads from storage. Called after an import replaces everything.
  void refresh() => state = ref.read(activityRepositoryProvider).load();

  Future<void> reset() async {
    await ref.read(activityRepositoryProvider).reset();
    state = ref.read(activityRepositoryProvider).load();
  }
}

final activityProvider =
    NotifierProvider<ActivityController, Map<String, DayActivity>>(
      ActivityController.new,
    );

/// Whether a game is waiting to be resumed. Refreshed whenever the game
/// controller saves or clears.
final hasSavedGameProvider = StateProvider<bool>(
  (ref) => ref.read(gameRepositoryProvider).hasSaved,
);

/// The saved board itself, re-read whenever [hasSavedGameProvider] flips.
final savedSnapshotProvider = Provider<GameSnapshot?>((ref) {
  ref.watch(hasSavedGameProvider);
  return ref.read(gameRepositoryProvider).load();
});
