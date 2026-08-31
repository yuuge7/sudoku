import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/daily_entry.dart';
import '../data/models/game_snapshot.dart';
import '../data/models/stats.dart';
import '../engine/difficulty.dart';
import '../engine/generator.dart';
import '../engine/hint_engine.dart';
import '../engine/units.dart';
import 'providers.dart';
import 'puzzle_isolate.dart';

enum GameStatus { idle, loading, playing, won, lost }

class GameUiState {
  const GameUiState({
    this.status = GameStatus.idle,
    this.snapshot,
    this.notesMode = false,
    this.paused = false,
    this.hint,
    this.conflicts = const {},
    this.wrong = const {},
    this.lastPlaced,
    this.flash = const {},
    this.canUndo = false,
    this.canRedo = false,
  });

  final GameStatus status;
  final GameSnapshot? snapshot;

  /// Digit taps write pencil marks instead of values.
  final bool notesMode;

  final bool paused;

  /// Current advice, shown as a banner until dismissed.
  final Hint? hint;

  /// Cells that duplicate a digit inside a row, column or box.
  final Set<int> conflicts;

  /// Cells that contradict the solution. Only tracked when the mistake limit
  /// is on — a zen run should not be told it is wrong.
  final Set<int> wrong;

  /// Most recent placement, used for the little pop animation.
  final int? lastPlaced;

  /// Cells belonging to a row, column or box that just got completed. Cleared
  /// again a moment later; purely a reward signal.
  final Set<int> flash;

  final bool canUndo;
  final bool canRedo;

  bool get isActive => status == GameStatus.playing;
  int get hintsLeft =>
      snapshot == null ? 0 : snapshot!.difficulty.hints - snapshot!.hintsUsed;

  GameUiState copyWith({
    GameStatus? status,
    GameSnapshot? snapshot,
    bool? notesMode,
    bool? paused,
    Hint? hint,
    bool clearHint = false,
    Set<int>? conflicts,
    Set<int>? wrong,
    int? lastPlaced,
    bool clearLastPlaced = false,
    Set<int>? flash,
    bool? canUndo,
    bool? canRedo,
  }) {
    return GameUiState(
      status: status ?? this.status,
      snapshot: snapshot ?? this.snapshot,
      notesMode: notesMode ?? this.notesMode,
      paused: paused ?? this.paused,
      hint: clearHint ? null : (hint ?? this.hint),
      conflicts: conflicts ?? this.conflicts,
      wrong: wrong ?? this.wrong,
      lastPlaced: clearLastPlaced ? null : (lastPlaced ?? this.lastPlaced),
      flash: flash ?? this.flash,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
    );
  }
}

/// Owns the board, the clock, and everything that can change either.
///
/// The undo stack lives in memory only: a resumed game keeps its digits and its
/// timer, but not its history, which is the trade every mobile Sudoku makes
/// rather than persisting an unbounded move log.
class GameController extends Notifier<GameUiState> {
  Timer? _timer;
  final List<Move> _undo = [];
  final List<Move> _redo = [];

  /// Set when the notifier goes away. Finishing a game does several awaited
  /// writes, and reading a provider after disposal throws -- so every step
  /// after an await checks this first.
  bool _disposed = false;

  @override
  GameUiState build() {
    ref.onDispose(() {
      _disposed = true;
      _stopTimer();
    });
    return const GameUiState();
  }

  // ------------------------------------------------------------------ startup

  Future<void> startNew(Difficulty difficulty) async {
    _reset();
    state = const GameUiState(status: GameStatus.loading);
    final snapshot = await generateSnapshot(difficulty: difficulty);
    _install(snapshot);
  }

  Future<void> startDaily(DateTime date) async {
    _reset();
    state = const GameUiState(status: GameStatus.loading);
    final snapshot = await generateDaily(date, DailyEntry.keyFor(date));
    _install(snapshot);
  }

  void startCustom(Puzzle puzzle) {
    _reset();
    _install(GameSnapshot.fromPuzzle(puzzle, isCustom: true));
  }

  /// Puts the saved game back on screen. Returns false when there is none.
  bool resumeSaved() {
    final snapshot = ref.read(gameRepositoryProvider).load();
    if (snapshot == null) return false;
    _reset();
    _install(snapshot, save: false);
    return true;
  }

  void _install(GameSnapshot snapshot, {bool save = true}) {
    state = GameUiState(
      status: GameStatus.playing,
      snapshot: snapshot,
      conflicts: _conflictsOf(snapshot.values),
      wrong: _wrongOf(snapshot),
    );
    if (save) _persist();
    ref.read(hasSavedGameProvider.notifier).state = true;
    _startTimer();
  }

  void _reset() {
    _stopTimer();
    _undo.clear();
    _redo.clear();
  }

  // -------------------------------------------------------------------- clock

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final snapshot = state.snapshot;
      if (snapshot == null || !state.isActive || state.paused) return;
      state = state.copyWith(
        snapshot: snapshot.copyWith(
          elapsedSeconds: snapshot.elapsedSeconds + 1,
        ),
      );
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _flashTimer?.cancel();
    _flashTimer = null;
  }

  void setPaused(bool paused) {
    if (!state.isActive) return;
    state = state.copyWith(paused: paused);
    if (paused) _persist();
  }

  /// Called when the app goes to the background: freeze the clock and save.
  void suspend() {
    if (!state.isActive) return;
    state = state.copyWith(paused: true);
    _persist();
  }

  // ------------------------------------------------------------------- moves

  void select(int index) {
    final snapshot = state.snapshot;
    if (snapshot == null || !state.isActive) return;
    state = state.copyWith(
      snapshot: snapshot.copyWith(selected: index),
      clearHint: true,
    );
  }

  void input(int digit) {
    if (state.notesMode) {
      toggleNote(digit);
    } else {
      placeDigit(digit);
    }
  }

  void placeDigit(int digit) {
    final snapshot = state.snapshot;
    final index = snapshot?.selected;
    if (snapshot == null || index == null || !state.isActive) return;
    if (snapshot.isGiven(index)) return;
    if (state.paused) return;

    final settings = ref.read(settingsProvider);
    final values = List<int>.of(snapshot.values);
    final notes = List<int>.of(snapshot.notes);

    // Tapping the digit already there clears the cell.
    final next = values[index] == digit ? 0 : digit;
    final move = _buildMove(
      index,
      next,
      values,
      notes,
      settings.autoCleanNotes,
    );

    values[index] = next;
    notes[index] = 0;
    if (next != 0 && settings.autoCleanNotes) {
      for (final peer in Units.peers[index]) {
        notes[peer] &= ~Units.maskOf(next);
      }
    }

    var mistakes = snapshot.mistakes;
    final isMistake =
        next != 0 &&
        next != snapshot.solution[index] &&
        settings.mistakesEnabled;
    if (isMistake) mistakes++;

    _pushUndo(move);
    _commit(
      snapshot.copyWith(values: values, notes: notes, mistakes: mistakes),
      lastPlaced: next == 0 ? null : index,
      mistake: isMistake,
    );
  }

  void toggleNote(int digit) {
    final snapshot = state.snapshot;
    final index = snapshot?.selected;
    if (snapshot == null || index == null || !state.isActive) return;
    if (snapshot.isGiven(index) || snapshot.values[index] != 0) return;

    final notes = List<int>.of(snapshot.notes);
    final before = notes[index];
    notes[index] = before ^ Units.maskOf(digit);

    _pushUndo(
      Move(
        index: index,
        beforeValue: snapshot.values[index],
        afterValue: snapshot.values[index],
        beforeNotes: before,
        afterNotes: notes[index],
      ),
    );
    _commit(snapshot.copyWith(notes: notes));
  }

  void erase() {
    final snapshot = state.snapshot;
    final index = snapshot?.selected;
    if (snapshot == null || index == null || !state.isActive) return;
    if (snapshot.isGiven(index)) return;
    if (snapshot.values[index] == 0 && snapshot.notes[index] == 0) return;

    final values = List<int>.of(snapshot.values);
    final notes = List<int>.of(snapshot.notes);
    _pushUndo(
      Move(
        index: index,
        beforeValue: values[index],
        afterValue: 0,
        beforeNotes: notes[index],
        afterNotes: 0,
      ),
    );
    values[index] = 0;
    notes[index] = 0;
    _commit(snapshot.copyWith(values: values, notes: notes));
  }

  /// Writes every legal candidate into every empty cell, as one undo step.
  /// Gated behind a setting because it removes most of the bookkeeping the
  /// game is made of.
  void fillNotes() {
    final snapshot = state.snapshot;
    if (snapshot == null || !state.isActive || state.paused) return;

    final notes = List<int>.of(snapshot.notes);
    final before = <int, int>{};
    final after = <int, int>{};

    for (var i = 0; i < Units.cells; i++) {
      if (snapshot.values[i] != 0) continue;
      var mask = Units.allDigits;
      for (final peer in Units.peers[i]) {
        final digit = snapshot.values[peer];
        if (digit != 0) mask &= ~Units.maskOf(digit);
      }
      if (notes[i] == mask) continue;
      before[i] = notes[i];
      after[i] = mask;
      notes[i] = mask;
    }
    if (after.isEmpty) return;

    _pushUndo(Move.bulk(before: before, after: after));
    _commit(snapshot.copyWith(notes: notes));
  }

  void toggleNotesMode() =>
      state = state.copyWith(notesMode: !state.notesMode, clearHint: true);

  void undo() {
    final snapshot = state.snapshot;
    if (snapshot == null || _undo.isEmpty || !state.isActive) return;
    final move = _undo.removeLast();
    _redo.add(move);

    final values = List<int>.of(snapshot.values);
    final notes = List<int>.of(snapshot.notes);

    if (move.isBulk) {
      move.bulkBefore!.forEach((index, mask) => notes[index] = mask);
      _commit(snapshot.copyWith(notes: notes), clearLastPlaced: true);
      return;
    }

    values[move.index] = move.beforeValue;
    notes[move.index] = move.beforeNotes;
    move.clearedNotes.forEach((index, mask) => notes[index] = mask);

    _commit(
      snapshot.copyWith(values: values, notes: notes, selected: move.index),
      clearLastPlaced: true,
    );
  }

  void redo() {
    final snapshot = state.snapshot;
    if (snapshot == null || _redo.isEmpty || !state.isActive) return;
    final move = _redo.removeLast();
    _undo.add(move);

    final values = List<int>.of(snapshot.values);
    final notes = List<int>.of(snapshot.notes);

    if (move.isBulk) {
      move.bulkAfter!.forEach((index, mask) => notes[index] = mask);
      _commit(snapshot.copyWith(notes: notes));
      return;
    }

    values[move.index] = move.afterValue;
    notes[move.index] = move.afterNotes;
    if (move.afterValue != 0) {
      for (final index in move.clearedNotes.keys) {
        notes[index] &= ~Units.maskOf(move.afterValue);
      }
    }

    _commit(
      snapshot.copyWith(values: values, notes: notes, selected: move.index),
      lastPlaced: move.afterValue == 0 ? null : move.index,
    );
  }

  // -------------------------------------------------------------------- hints

  /// Spends a hint and shows the reasoning. The digit is not placed: the banner
  /// offers that as a separate tap, so a hint can be used to learn rather than
  /// to skip.
  void requestHint() {
    final snapshot = state.snapshot;
    if (snapshot == null || !state.isActive || state.hintsLeft <= 0) return;

    final hint = HintEngine.next(snapshot.values, snapshot.solution);
    if (hint == null) return;

    state = state.copyWith(
      snapshot: snapshot.copyWith(
        hintsUsed: snapshot.hintsUsed + 1,
        selected: hint.index,
      ),
      hint: hint,
    );
    _persist();
  }

  void applyHint() {
    final hint = state.hint;
    if (hint == null || hint.digit == null) {
      dismissHint();
      return;
    }
    select(hint.index);
    placeDigit(hint.digit!);
  }

  void dismissHint() => state = state.copyWith(clearHint: true);

  // ------------------------------------------------------------------ endgame

  void restart() {
    final snapshot = state.snapshot;
    if (snapshot == null) return;
    _reset();
    _install(
      GameSnapshot(
        givens: snapshot.givens,
        solution: snapshot.solution,
        values: List<int>.of(snapshot.givens),
        notes: List<int>.filled(Units.cells, 0),
        difficulty: snapshot.difficulty,
        seed: snapshot.seed,
        elapsedSeconds: 0,
        mistakes: 0,
        hintsUsed: 0,
        startedAt: DateTime.now(),
        dailyKey: snapshot.dailyKey,
        isCustom: snapshot.isCustom,
      ),
    );
  }

  /// Leaves the board but keeps the save, so Continue works from the home
  /// screen.
  void leave() {
    _persist();
    _stopTimer();
    state = const GameUiState();
  }

  /// Throws the game away — used after a win or a loss.
  Future<void> discard() async {
    _reset();
    await ref.read(gameRepositoryProvider).clear();
    if (_disposed) return;
    ref.read(hasSavedGameProvider.notifier).state = false;
    state = const GameUiState();
  }

  // ----------------------------------------------------------------- internals

  Move _buildMove(
    int index,
    int nextValue,
    List<int> values,
    List<int> notes,
    bool autoClean,
  ) {
    final cleared = <int, int>{};
    if (nextValue != 0 && autoClean) {
      final bit = Units.maskOf(nextValue);
      for (final peer in Units.peers[index]) {
        if (notes[peer] & bit != 0) cleared[peer] = notes[peer];
      }
    }
    return Move(
      index: index,
      beforeValue: values[index],
      afterValue: nextValue,
      beforeNotes: notes[index],
      afterNotes: 0,
      clearedNotes: cleared,
    );
  }

  void _pushUndo(Move move) {
    _undo.add(move);
    _redo.clear();
  }

  void _commit(
    GameSnapshot snapshot, {
    int? lastPlaced,
    bool clearLastPlaced = false,
    bool mistake = false,
  }) {
    final settings = ref.read(settingsProvider);
    if (mistake) {
      ref.read(settingsProvider.notifier).errorFeedback();
    } else {
      ref.read(settingsProvider.notifier).tapFeedback();
    }

    final flash = settings.completionFlash && lastPlaced != null
        ? _completedUnits(snapshot.values, lastPlaced)
        : const <int>{};

    state = state.copyWith(
      snapshot: snapshot,
      conflicts: _conflictsOf(snapshot.values),
      wrong: _wrongOf(snapshot),
      lastPlaced: lastPlaced,
      clearLastPlaced: clearLastPlaced,
      flash: flash,
      clearHint: true,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    );
    if (flash.isNotEmpty) _scheduleFlashClear();

    if (snapshot.isSolved) {
      _finish(won: true);
      return;
    }
    if (settings.mistakesEnabled &&
        snapshot.mistakes >= settings.mistakeLimit) {
      _finish(won: false);
      return;
    }
    _persist();
  }

  Future<void> _finish({required bool won}) async {
    final snapshot = state.snapshot!;
    _stopTimer();
    state = state.copyWith(
      status: won ? GameStatus.won : GameStatus.lost,
      clearHint: true,
    );

    if (won) ref.read(settingsProvider.notifier).successFeedback();

    await ref.read(gameRepositoryProvider).clear();
    if (_disposed) return;
    ref.read(hasSavedGameProvider.notifier).state = false;

    // Hand-entered grids are the player's own puzzles; they do not belong in
    // the leaderboard.
    if (snapshot.isCustom) return;

    final result = GameResult(
      difficulty: snapshot.difficulty,
      seconds: snapshot.elapsedSeconds,
      mistakes: snapshot.mistakes,
      hintsUsed: snapshot.hintsUsed,
      won: won,
      finishedAt: DateTime.now(),
      isDaily: snapshot.isDaily,
    );

    await ref.read(statsProvider.notifier).record(result);
    if (_disposed) return;
    await ref.read(activityProvider.notifier).record(result);
    if (_disposed) return;

    if (_disposed) return;
    if (won && snapshot.dailyKey != null) {
      await ref
          .read(dailyProvider.notifier)
          .record(
            DailyEntry(
              dayKey: snapshot.dailyKey!,
              difficulty: snapshot.difficulty,
              seconds: snapshot.elapsedSeconds,
              mistakes: snapshot.mistakes,
              hintsUsed: snapshot.hintsUsed,
            ),
          );
    }
  }

  void _persist() {
    final snapshot = state.snapshot;
    if (snapshot == null || state.status != GameStatus.playing) return;
    ref.read(gameRepositoryProvider).save(snapshot);
  }

  Timer? _flashTimer;

  void _scheduleFlashClear() {
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 520), () {
      if (_disposed || state.flash.isEmpty) return;
      state = state.copyWith(flash: const {});
    });
  }

  /// Cells of every row, column or box completed by the placement at [index] —
  /// and only if the completed unit is actually correct, so filling a line with
  /// a wrong digit does not get celebrated.
  Set<int> _completedUnits(List<int> values, int index) {
    final snapshot = state.snapshot;
    final out = <int>{};
    for (final unitId in Units.unitIdsOf[index]) {
      final unit = Units.all[unitId];
      final complete = unit.every(
        (i) =>
            values[i] != 0 &&
            (snapshot == null || values[i] == snapshot.solution[i]),
      );
      if (complete) out.addAll(unit);
    }
    return out;
  }

  Set<int> _conflictsOf(List<int> values) {
    final out = <int>{};
    for (final unit in Units.all) {
      final seen = <int, int>{};
      for (final index in unit) {
        final value = values[index];
        if (value == 0) continue;
        final previous = seen[value];
        if (previous != null) {
          out
            ..add(index)
            ..add(previous);
        } else {
          seen[value] = index;
        }
      }
    }
    return out;
  }

  Set<int> _wrongOf(GameSnapshot snapshot) {
    if (!ref.read(settingsProvider).mistakesEnabled) return const {};
    final out = <int>{};
    for (var i = 0; i < Units.cells; i++) {
      final value = snapshot.values[i];
      if (value != 0 && value != snapshot.solution[i]) out.add(i);
    }
    return out;
  }
}

final gameProvider = NotifierProvider<GameController, GameUiState>(
  GameController.new,
);
