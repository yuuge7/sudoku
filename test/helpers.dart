import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:sudoku/data/hive_boxes.dart';
import 'package:sudoku/l10n/app_localizations.dart';
import 'package:sudoku/theme/brutal_theme.dart';
import 'package:sudoku/theme/tokens.dart';

/// Hive in a throwaway directory.
///
/// [HiveBoxes.init] goes through `initFlutter`, which needs the path_provider
/// plugin; tests skip that and point Hive at a temp folder directly.
Future<Directory> openTestHive() async {
  final dir = await Directory.systemTemp.createTemp('sudoku_test');
  Hive.init(dir.path);
  await Future.wait([
    Hive.openBox<dynamic>(HiveBoxes.game),
    Hive.openBox<dynamic>(HiveBoxes.stats),
    Hive.openBox<dynamic>(HiveBoxes.daily),
    Hive.openBox<dynamic>(HiveBoxes.settings),
    Hive.openBox<dynamic>(HiveBoxes.activity),
  ]);
  return dir;
}

/// Best-effort teardown.
///
/// A widget test that writes to Hive leaves the write queued: `testWidgets`
/// runs the body in a zone with a fake clock, so Hive's internal scheduling
/// never drains once the body ends and `Hive.close()` would wait forever. The
/// timeout caps that, and Windows may still hold the files afterwards — which
/// is fine, the OS reaps the temp directory.
Future<void> closeTestHive(Directory dir) async {
  await Hive.close().timeout(
    const Duration(seconds: 2),
    onTimeout: () => <void>[],
  );
  try {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  } on FileSystemException {
    // Locked by the still-closing boxes; nothing worth failing a test over.
  }
}

/// Wraps a screen with everything it expects: providers, theme, localization.
Widget wrapForTest(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: buildBrutalTheme(BrutalPalettes.acid, Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}
