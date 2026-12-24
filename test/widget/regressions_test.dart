import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/app.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/data/models/app_settings.dart';
import 'package:sudoku/engine/generator.dart';
import 'package:sudoku/engine/solver.dart';
import 'package:sudoku/screens/custom/custom_screen.dart';
import 'package:sudoku/screens/daily/daily_screen.dart';
import 'package:sudoku/screens/game/board_view.dart';
import 'package:sudoku/screens/game/game_screen.dart';
import 'package:sudoku/screens/home/home_screen.dart';
import 'package:sudoku/state/game_controller.dart';
import 'package:sudoku/state/providers.dart';
import 'package:sudoku/theme/tokens.dart';
import 'package:sudoku/theme/widgets/brutal_widgets.dart';

import '../helpers.dart';

const _easy =
    '530070000600195000098000060800060003400803001700020006060000280000419005000080079';

List<int> _parse(String s) => s.split('').map(int.parse).toList();

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  late Directory dir;

  Future<void> saveSettings(AppSettings settings) =>
      HiveBoxes.box(HiveBoxes.settings).put('settings', settings.toJson());

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await openTestHive();
    await saveSettings(const AppSettings(haptics: false, animations: false));
  });

  tearDown(() => closeTestHive(dir));

  group('palettes', () {
    for (final palette in BrutalPalettes.all) {
      for (final brightness in Brightness.values) {
        test('${palette.id} ${brightness.name} is readable', () {
          final t = palette.tokens(brightness);
          // Body text needs 4.5:1 under WCAG AA.
          final pairs = {
            'entered digit on board': (t.info, t.surface),
            'text on accent': (t.onAccent, t.accent),
            'text on danger': (t.onDanger, t.danger),
            'text on support': (t.onSupport, t.support),
            'text on surface': (t.ink, t.surface),
            'text on paper': (t.ink, t.paper),
          };
          pairs.forEach((name, pair) {
            expect(
              _contrast(pair.$1, pair.$2),
              greaterThanOrEqualTo(4.5),
              reason: name,
            );
          });
        });
      }
    }
  });

  testWidgets('buttons stay still when haptics are off', (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );

    Future<void> tapWith({required bool enabled}) async {
      await tester.pumpWidget(
        wrapForTest(
          BrutalHaptics(
            enabled: enabled,
            child: BrutalButton(label: 'GO', onTap: () {}),
          ),
        ),
      );
      await tester.tap(find.text('GO'));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tapWith(enabled: false);
    expect(calls, isEmpty);
    await tapWith(enabled: true);
    expect(calls, hasLength(1));
  });

  testWidgets('the app passes the haptics setting down', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SudokuApp()));
    await tester.pump();
    final scope = tester.widget<BrutalHaptics>(find.byType(BrutalHaptics));
    expect(scope.enabled, isFalse);
  });

  testWidgets('an unknown language falls back instead of failing', (
    tester,
  ) async {
    await tester.runAsync(
      () => saveSettings(const AppSettings(haptics: false, localeCode: '')),
    );
    await tester.pumpWidget(const ProviderScope(child: SudokuApp()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('icon-only buttons have spoken names', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrapForTest(const HomeScreen()));
    await tester.pump();
    expect(find.bySemanticsLabel('SETTINGS'), findsOneWidget);
    expect(find.bySemanticsLabel('STATS'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a cell speaks its notes, its digit and its state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final container = ProviderContainer();
    container.read(gameProvider.notifier)
      ..startCustom(Generator.fromGivens(_parse(_easy))!)
      ..select(2)
      ..toggleNote(1)
      ..toggleNote(4)
      ..select(3)
      ..placeDigit(3);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SudokuApp()),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel('R1C3, NOTES 1 4'), findsOneWidget);
    expect(find.bySemanticsLabel('R1C4, 3, WRONG DIGIT'), findsOneWidget);
    expect(find.bySemanticsLabel('R1C2, 3, CONFLICT'), findsOneWidget);
    expect(find.bySemanticsLabel('R1C6, EMPTY'), findsOneWidget);

    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('a large system font does not push digits out of the board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    container.read(gameProvider.notifier)
      ..startCustom(Generator.fromGivens(_parse(_easy))!)
      ..fillNotes();
    final state = container.read(gameProvider);
    await tester.pumpWidget(
      wrapForTest(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: BoardView(
              snapshot: state.snapshot!,
              state: state,
              settings: const AppSettings(),
              onTapCell: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    // Riverpod batches refreshes on a zero-length timer.
    await tester.pump(const Duration(milliseconds: 1));
    container.dispose();
  });

  testWidgets('a custom grid cannot be edited while it is checked', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(wrapForTest(const CustomScreen()));

    // Two consistent rows are enough to pass the clue count. Entry walks
    // forward by itself.
    for (final digit in '123456789456789123'.split('')) {
      await tester.tap(find.widgetWithText(BrutalPressable, digit));
      await tester.pump();
    }
    expect(find.text('18/81 FILLED'), findsOneWidget);

    await tester.tap(find.text('VALIDATE & PLAY'));
    await tester.pump();
    await tester.tap(find.text('CLEAR'));
    await tester.pump();
    expect(find.text('18/81 FILLED'), findsOneWidget);

    for (var i = 0; i < 50; i++) {
      if (find.text('MORE THAN ONE SOLUTION').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.text('MORE THAN ONE SOLUTION'), findsOneWidget);
  });

  group('starting over a saved game', () {
    Future<ProviderContainer> homeWithSave(
      WidgetTester tester, {
      required bool started,
    }) async {
      await tester.binding.setSurfaceSize(const Size(400, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer();
      final game = container.read(gameProvider.notifier)
        ..startCustom(Generator.fromGivens(_parse(_easy))!);
      if (started) {
        game
          ..select(2)
          ..placeDigit(4);
      }
      game.leave();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SudokuApp(),
        ),
      );
      await tester.pump();
      return container;
    }

    Future<void> close(WidgetTester tester, ProviderContainer c) async {
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    }

    testWidgets('asks first, and Cancel keeps the save', (tester) async {
      final container = await homeWithSave(tester, started: true);
      await tester.tap(find.text('HARD'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('REPLACE SAVED GAME?'), findsOneWidget);

      await tester.tap(find.text('CANCEL'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GameScreen), findsNothing);
      expect(container.read(gameProvider).status, GameStatus.idle);
      expect(container.read(savedSnapshotProvider)!.values[2], 4);
      await close(tester, container);
    });

    testWidgets('goes ahead when told to', (tester) async {
      final container = await homeWithSave(tester, started: true);
      await tester.tap(find.text('HARD'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('START NEW'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GameScreen), findsOneWidget);
      await close(tester, container);
    });

    testWidgets('does not ask about an untouched one', (tester) async {
      final container = await homeWithSave(tester, started: false);
      await tester.tap(find.text('HARD'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('REPLACE SAVED GAME?'), findsNothing);
      expect(find.byType(GameScreen), findsOneWidget);
      await close(tester, container);
    });

    testWidgets('the daily screen asks as well', (tester) async {
      final container = await homeWithSave(tester, started: true);
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('PLAY TODAY'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('REPLACE SAVED GAME?'), findsOneWidget);
      expect(container.read(gameProvider).status, GameStatus.idle);
      await close(tester, container);
    });
  });

  testWidgets('the day changes at midnight without a restart', (tester) async {
    var now = DateTime(2026, 12, 31, 23, 59, 30);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    expect(container.read(todayProvider), DateTime(2026, 12, 31));

    now = DateTime(2027, 1, 1, 0, 0, 1);
    await tester.pump(const Duration(seconds: 31));
    expect(container.read(todayProvider), DateTime(2027));

    container.dispose();
  });

  testWidgets('a double tap on Home does not pop the home screen too', (
    tester,
  ) async {
    final container = ProviderContainer();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SudokuApp()),
    );
    await tester.pump();
    container
        .read(gameProvider.notifier)
        .startCustom(Generator.fromGivens(Solver.solve(_parse(_easy))!)!);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final home = tester.widget<BrutalButton>(
      find.widgetWithText(BrutalButton, 'HOME'),
    );
    home.onTap!();
    home.onTap!();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(GameScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
