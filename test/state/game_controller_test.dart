import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/app_settings.dart';
import 'package:sudoku/engine/generator.dart';
import 'package:sudoku/engine/units.dart';
import 'package:sudoku/state/game_controller.dart';
import 'package:sudoku/state/providers.dart';

import '../helpers.dart';

const _easy =
    '530070000600195000098000060800060003400803001700020006060000280000419005000080079';

List<int> _parse(String s) =>
    s.split('').map((c) => c == '.' ? 0 : int.parse(c)).toList();

void main() {
  late Directory dir;
  late ProviderContainer container;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
    // Haptics and sound go through platform channels that do not exist in a
    // unit test; turn them off rather than mocking the channel.
    await HiveBoxes.box(HiveBoxes.settings)
        .put('settings', const AppSettings(haptics: false).toJson());
    container = ProviderContainer();
  });

  tearDown(() async {
    container.dispose();
    await closeTestHive(dir);
  });

  GameController start() {
    final controller = container.read(gameProvider.notifier);
    // startCustom skips generation, so these tests stay synchronous and fast.
    controller.startCustom(Generator.fromGivens(_parse(_easy))!);
    return controller;
  }

  int firstEmpty() => container.read(gameProvider).snapshot!.values.indexOf(0);

  test('places a digit and tracks progress', () {
    final controller = start();
    final index = firstEmpty();
    final answer = container.read(gameProvider).snapshot!.solution[index];

    controller.select(index);
    controller.placeDigit(answer);

    final state = container.read(gameProvider);
    expect(state.snapshot!.values[index], answer);
    expect(state.wrong, isEmpty);
    expect(state.canUndo, isTrue);
  });

  test('counts a wrong digit as a mistake and flags the cell', () {
    final controller = start();
    final index = firstEmpty();
    final answer = container.read(gameProvider).snapshot!.solution[index];
    final wrong = answer == 9 ? 1 : 9;

    controller.select(index);
    controller.placeDigit(wrong);

    final state = container.read(gameProvider);
    expect(state.snapshot!.mistakes, 1);
    expect(state.wrong, contains(index));
  });

  test('never overwrites a given', () {
    final controller = start();
    final snapshot = container.read(gameProvider).snapshot!;
    final given = snapshot.givens.indexWhere((v) => v != 0);

    controller.select(given);
    controller.placeDigit(1);

    expect(
      container.read(gameProvider).snapshot!.values[given],
      snapshot.givens[given],
    );
  });

  test('undo and redo restore the board exactly', () {
    final controller = start();
    final index = firstEmpty();
    final answer = container.read(gameProvider).snapshot!.solution[index];

    controller.select(index);
    controller.placeDigit(answer);
    controller.undo();
    expect(container.read(gameProvider).snapshot!.values[index], 0);

    controller.redo();
    expect(container.read(gameProvider).snapshot!.values[index], answer);
  });

  test('notes toggle on and off, and clear when a digit lands', () {
    final controller = start();
    final index = firstEmpty();

    controller.select(index);
    controller.toggleNote(4);
    expect(
      container.read(gameProvider).snapshot!.notes[index],
      Units.maskOf(4),
    );

    controller.toggleNote(4);
    expect(container.read(gameProvider).snapshot!.notes[index], 0);

    controller.toggleNote(4);
    controller.placeDigit(
      container.read(gameProvider).snapshot!.solution[index],
    );
    expect(container.read(gameProvider).snapshot!.notes[index], 0);
  });

  test('a hint names a technique and does not place the digit itself', () {
    final controller = start();
    controller.requestHint();

    final state = container.read(gameProvider);
    expect(state.hint, isNotNull);
    expect(state.hint!.digit, state.snapshot!.solution[state.hint!.index]);
    expect(state.snapshot!.values[state.hint!.index], 0);
    expect(state.snapshot!.hintsUsed, 1);

    controller.applyHint();
    final after = container.read(gameProvider).snapshot!;
    expect(after.values[state.hint!.index], state.hint!.digit);
  });

  test('filling the last cell wins the game', () {
    final controller = start();
    final snapshot = container.read(gameProvider).snapshot!;

    for (var i = 0; i < Units.cells; i++) {
      if (snapshot.values[i] != 0) continue;
      controller.select(i);
      controller.placeDigit(snapshot.solution[i]);
    }

    expect(container.read(gameProvider).status, GameStatus.won);
  });

  test('custom games are not written into the statistics', () async {
    final controller = start();
    final snapshot = container.read(gameProvider).snapshot!;
    for (var i = 0; i < Units.cells; i++) {
      if (snapshot.values[i] != 0) continue;
      controller.select(i);
      controller.placeDigit(snapshot.solution[i]);
    }
    await Future<void>.delayed(Duration.zero);

    expect(container.read(statsProvider).totalPlayed, 0);
  });

  test('the board survives a save and reload', () {
    final controller = start();
    final index = firstEmpty();
    final answer = container.read(gameProvider).snapshot!.solution[index];
    controller.select(index);
    controller.placeDigit(answer);

    final reloaded = container.read(gameRepositoryProvider).load();
    expect(reloaded, isNotNull);
    expect(reloaded!.values[index], answer);
  });
}
