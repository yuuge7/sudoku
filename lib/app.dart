import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_localizations.dart';
import 'screens/home/home_screen.dart';
import 'state/game_controller.dart';
import 'state/providers.dart';
import 'theme/brutal_theme.dart';
import 'theme/tokens.dart';
import 'theme/widgets/brutal_widgets.dart';

class SudokuApp extends ConsumerWidget {
  const SudokuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final palette = BrutalPalettes.byId(settings.paletteId);
    // An imported settings file may name a language this build does not have.
    final locale = AppLocalizations.supportedLocales
        .where((l) => l.languageCode == settings.localeCode)
        .firstOrNull;

    return MaterialApp(
      title: 'Sudoku',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: buildBrutalTheme(palette, Brightness.light),
      darkTheme: buildBrutalTheme(palette, Brightness.dark),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) =>
          BrutalHaptics(enabled: settings.haptics, child: child!),
      home: const _LifecycleGate(child: HomeScreen()),
    );
  }
}

/// Freezes the clock and saves the board whenever the app leaves the
/// foreground, so a swipe-away never costs progress.
class _LifecycleGate extends ConsumerStatefulWidget {
  const _LifecycleGate({required this.child});

  final Widget child;

  @override
  ConsumerState<_LifecycleGate> createState() => _LifecycleGateState();
}

class _LifecycleGateState extends ConsumerState<_LifecycleGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(gameProvider.notifier).suspend();
    } else if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
