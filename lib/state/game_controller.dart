import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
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
    this.hintStep = 0,
    this.paidHint,
    this.conflicts = const {},
    this.wrong = const {},
    this.lastPlaced,
    this.flash = const {},
    this.canUndo = false,
    this.canRedo = false,
    this.isRecord = false,
  });

  final GameStatus status;
  final GameSnapshot? snapshot;

  /// Digit taps write pencil marks instead of values.
  final bool notesMode;

  final bool paused;

  /// Current advice, shown as a banner until dismissed.
  final Hint? hint;

  /// Which of the hint's steps is being explained. Kept when the banner closes,
  /// so that reopening it carries on from the same sentence.
  final int hintStep;

  /// The last hint paid for, until a digit changes. Looking closer at a cell or
  /// writing a note closes the banner, and that must not cost another hint.
  final Hint? paidHint;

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

  /// Set on a win that beat the previous best time for its difficulty.
  final bool isRecord;

  bool get isActive => status == GameStatus.playing;

  /// Never negative: a game saved before a tier's allowance was lowered can have
  /// used more hints than it is now granted.
  int get hintsLeft => snapshot == null
      ? 0
      : max(0, snapshot!.difficulty.hints - snapshot!.hintsUsed);

  bool get canHint => paidHint != null || hintsLeft > 0;

  GameUiState copyWith({
    GameStatus? status,
    GameSnapshot? snapshot,
    bool? notesMode,
    bool? paused,
    Hint? hint,
    bool clearHint = false,
    int? hintStep,
    Hint? paidHint,
    bool clearPaidHint = false,
    Set<int>? conflicts,
    Set<int>? wrong,
    int? lastPlaced,
    bool clearLastPlaced = false,
    Set<int>? flash,
    bool? canUndo,
    bool? canRedo,
    bool? isRecord,
  }) {
    return GameUiState(
      status: status ?? this.status,
      snapshot: snapshot ?? this.snapshot,
      notesMode: notesMode ?? this.notesMode,
      paused: paused ?? this.paused,
      hint: clearHint ? null : (hint ?? this.hint),
      hintStep: hintStep ?? this.hintStep,
      paidHint: clearPaidHint ? null : (paidHint ?? this.paidHint),
      conflicts: conflicts ?? this.conflicts,
      wrong: wrong ?? this.wrong,
      lastPlaced: clearLastPlaced ? null : (lastPlaced ?? this.lastPlaced),
      flash: flash ?? this.flash,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isRecord: isRecord ?? this.isRecord,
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

  /// Bumped whenever the board changes hands. Generation is asynchronous, so a
  /// puzzle that arrives after the player left must be dropped, not installed
  /// over whatever is there now.
  int _session = 0;

  /// The app went to the background while a puzzle was still being generated.
  bool _suspendedWhileLoading = false;

  @override
  GameUiState build() {
    ref.onDispose(() {
      _disposed = true;
      _stopTimer();
      _cancelFlash();
    });
    return const GameUiState();
  }

  // ------------------------------------------------------------------ startup

  Future<void> startNew(Difficulty difficulty) async {
    _reset();
    state = const GameUiState(status: GameStatus.loading);
    final session = _session;
    final snapshot = await generateSnapshot(difficulty: difficulty);
    if (_disposed || session != _session) return;
    _install(snapshot);
  }

  Future<void> startDaily(DateTime date) async {
    _reset();
    state = const GameUiState(status: GameStatus.loading);
    final session = _session;
    final snapshot = await generateDaily(date, DailyEntry.keyFor(date));
    if (_disposed || session != _session) return;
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
      paused: _suspendedWhileLoading,
    );
    _suspendedWhileLoading = false;
    // A hand-entered grid can arrive complete. There is no move left to make on
    // it, so nothing else would ever end the game.
    if (snapshot.isSolved) {
      _finish(won: true);
      return;
    }
    if (save) _persist();
    ref.invalidate(savedSnapshotProvider);
    _startTimer();
  }

  void _reset() {
    _session++;
    _suspendedWhileLoading = false;
    _stopTimer();
    _cancelFlash();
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
  }

  void _cancelFlash() {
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
    if (state.status == GameStatus.loading) _suspendedWhileLoading = true;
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

    // Always counted, even with the limit off: a zen run is not told it is
    // wrong, but it must not be scored as flawless either.
    final isWrong = next != 0 && next != snapshot.solution[index];
    final isMistake = isWrong && settings.mistakesEnabled;
    final isSilent = isWrong && !settings.mistakesEnabled;

    _pushUndo(move);
    _commit(
      snapshot.copyWith(
        values: values,
        notes: notes,
        mistakes: snapshot.mistakes + (isMistake ? 1 : 0),
        silentMistakes: snapshot.silentMistakes + (isSilent ? 1 : 0),
      ),
      lastPlaced: next == 0 ? null : index,
      mistake: isMistake,
    );
  }

  void toggleNote(int digit) {
    final snapshot = state.snapshot;
    final index = snapshot?.selected;
    if (snapshot == null || index == null || !state.isActive) return;
    if (state.paused) return;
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
    if (snapshot.isGiven(index) || state.paused) return;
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
    if (state.paused) return;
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
    if (state.paused) return;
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
    if (snapshot == null || !state.isActive || !state.canHint) return;
    // The advice on screen is still the next step; asking again would only
    // spend a second hint on the same sentence.
    if (state.paused || state.hint != null) return;

    final paid = state.paidHint;
    if (paid != null) {
      state = state.copyWith(hint: paid);
      _showHintStep(state.hintStep);
      return;
    }

    final hint = HintEngine.next(snapshot.values, snapshot.solution);
    if (hint == null) return;

    state = state.copyWith(
      snapshot: snapshot.copyWith(hintsUsed: snapshot.hintsUsed + 1),
      hint: hint,
      paidHint: hint,
    );
    _showHintStep(0);
    _persist();
  }

  /// Moves on to the next sentence of the hint. Part of the same hint, so free.
  void nextHintStep() {
    final hint = state.hint;
    if (state.paused || hint == null) return;
    if (state.hintStep < hint.steps.length - 1) {
      _showHintStep(state.hintStep + 1);
    }
  }

  /// The answer's cell is only selected once the reasoning gets there. Until
  /// then nothing is, so the cells being talked about stand out alone.
  void _showHintStep(int step) {
    final hint = state.hint!;
    final isLast = step >= hint.steps.length - 1;
    state = state.copyWith(
      hintStep: step,
      snapshot: state.snapshot!.copyWith(
        selected: hint.index,
        clearSelection: !isLast,
      ),
    );
  }

  void applyHint() {
    if (state.paused) return;
    final hint = state.hint;
    if (hint == null || hint.digit == null) {
      dismissHint();
      return;
    }
    select(hint.index);
    placeDigit(hint.digit!);
  }

  /// Closes the hint with the cursor on the cell it is about, so the player can
  /// fill it in without hunting for it.
  void dismissHint() {
    final hint = state.hint;
    if (hint != null) select(hint.index);
  }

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
    _reset();
    ref.invalidate(savedSnapshotProvider);
    state = const GameUiState();
  }

  /// Throws the game away — used after a win or a loss.
  Future<void> discard() async {
    _reset();
    final session = _session;
    await ref.read(gameRepositoryProvider).clear();
    if (_disposed) return;
    ref.invalidate(savedSnapshotProvider);
    if (session == _session) state = const GameUiState();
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
      clearPaidHint: !listEquals(state.snapshot?.values, snapshot.values),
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
    // Only a mistake can lose the game. The limit can be lowered between two
    // sittings, and the next correct digit must not be the one that ends it.
    if (mistake && snapshot.mistakes >= settings.mistakeLimit) {
      _finish(won: false);
      return;
    }
    _persist();
  }

  Future<void> _finish({required bool won}) async {
    final snapshot = state.snapshot!;
    _stopTimer();
    // Compared before the result is recorded, while the old best still stands.
    final best = ref.read(statsProvider)[snapshot.difficulty].bestSeconds;
    state = state.copyWith(
      status: won ? GameStatus.won : GameStatus.lost,
      clearHint: true,
      isRecord:
          won &&
          !snapshot.isCustom &&
          (best == 0 || snapshot.elapsedSeconds < best),
    );

    if (won) ref.read(settingsProvider.notifier).successFeedback();

    // Everything is started before the first await. Hive applies a write in
    // memory at once, so the cleared save and the recorded result cannot be
    // separated by the app being closed in between.
    final writes = <Future<void>>[ref.read(gameRepositoryProvider).clear()];
    ref.invalidate(savedSnapshotProvider);

    // Hand-entered grids are the player's own puzzles; they do not belong in
    // the leaderboard.
    if (!snapshot.isCustom) {
      final result = GameResult(
        difficulty: snapshot.difficulty,
        seconds: snapshot.elapsedSeconds,
        mistakes: snapshot.totalMistakes,
        hintsUsed: snapshot.hintsUsed,
        won: won,
        finishedAt: DateTime.now(),
        isDaily: snapshot.isDaily,
      );
      writes
        ..add(ref.read(statsProvider.notifier).record(result))
        ..add(ref.read(activityProvider.notifier).record(result));

      if (won && snapshot.dailyKey != null) {
        writes.add(
          ref
              .read(dailyProvider.notifier)
              .record(
                DailyEntry(
                  dayKey: snapshot.dailyKey!,
                  difficulty: snapshot.difficulty,
                  seconds: snapshot.elapsedSeconds,
                  mistakes: snapshot.totalMistakes,
                  hintsUsed: snapshot.hintsUsed,
                ),
              ),
        );
      }
    }
    await Future.wait(writes);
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
