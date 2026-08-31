import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../engine/hint_engine.dart';
import '../../engine/units.dart';
import '../../state/game_controller.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';
import 'board_view.dart';
import 'number_pad.dart';

class GameScreen extends ConsumerWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameProvider);
    final settings = ref.watch(settingsProvider);
    final snapshot = state.snapshot;

    if (state.status == GameStatus.loading || snapshot == null) {
      return const _GeneratingScreen();
    }

    final controller = ref.read(gameProvider.notifier);
    final finished =
        state.status == GameStatus.won || state.status == GameStatus.lost;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (finished) {
          await controller.discard();
          if (context.mounted) Navigator.of(context).pop();
          return;
        }
        if (!settings.confirmOnQuit) {
          controller.leave();
          if (context.mounted) Navigator.of(context).pop();
          return;
        }
        final leave = await _confirmQuit(context);
        if (leave == true) {
          controller.leave();
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > constraints.maxHeight;
                final board = Stack(
                  children: [
                    BoardView(
                      snapshot: snapshot,
                      state: state,
                      settings: settings,
                      onTapCell: controller.select,
                    ),
                    if (state.paused && !finished)
                      Positioned.fill(
                        child: _PauseVeil(
                          onResume: () => controller.setPaused(false),
                        ),
                      ),
                  ],
                );

                final controls = Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.hint != null)
                      _HintBanner(
                        hint: state.hint!,
                        animate: settings.animations,
                        onPlace: controller.applyHint,
                        onDismiss: controller.dismissHint,
                      ),
                    if (state.hint != null) const SizedBox(height: 12),
                    GameToolbar(
                      canUndo: state.canUndo,
                      canRedo: state.canRedo,
                      notesMode: state.notesMode,
                      hintsLeft: state.hintsLeft,
                      showFill: settings.autoNotesButton,
                      onFill: controller.fillNotes,
                      onUndo: controller.undo,
                      onRedo: controller.redo,
                      onErase: controller.erase,
                      onNotes: controller.toggleNotesMode,
                      onHint: controller.requestHint,
                    ),
                    const SizedBox(height: 12),
                    NumberPad(
                      snapshot: snapshot,
                      notesMode: state.notesMode,
                      showRemaining: settings.showRemaining,
                      onDigit: controller.input,
                      onNote: controller.toggleNote,
                    ),
                  ],
                );

                return Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _GameHeader(
                          state: state,
                          showTimer: settings.showTimer,
                          mistakeLimit: settings.mistakeLimit,
                          onBack: () => Navigator.of(context).maybePop(),
                          onPause: () => controller.setPaused(!state.paused),
                        ),
                        const SizedBox(height: 14),
                        if (wide)
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: Center(child: board)),
                                const SizedBox(width: 20),
                                Expanded(child: controls),
                              ],
                            ),
                          )
                        else ...[
                          Expanded(child: Center(child: board)),
                          controls,
                        ],
                      ],
                    ),
                    if (finished)
                      Positioned.fill(
                        child: _EndOverlay(
                          won: state.status == GameStatus.won,
                          animate: settings.animations,
                          onHome: () async {
                            await controller.discard();
                            if (context.mounted) Navigator.of(context).pop();
                          },
                          onAgain: () {
                            final difficulty = snapshot.difficulty;
                            controller.discard().then((_) {
                              controller.startNew(difficulty);
                            });
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static Future<bool?> _confirmQuit(BuildContext context) {
    final l10n = context.l10n;
    return showBrutalDialog<bool>(
      context: context,
      title: l10n.quitTitle,
      body: l10n.quitBody,
      actions: [
        BrutalButton(
          label: l10n.quit,
          expand: true,
          color: context.brutal.danger,
          onTap: () => Navigator.of(context).pop(true),
        ),
        BrutalButton(
          label: l10n.cancel,
          expand: true,
          onTap: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

class _GeneratingScreen extends StatelessWidget {
  const _GeneratingScreen();

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 54, height: 54, color: t.accent)
                .animate(onPlay: (c) => c.repeat())
                .rotate(duration: 900.ms, begin: 0, end: 0.25)
                .then()
                .scaleXY(begin: 1, end: 0.7, duration: 300.ms),
            const SizedBox(height: 22),
            Text(context.l10n.generating, style: BrutalType.label(t.ink)),
          ],
        ),
      ),
    );
  }
}

class _GameHeader extends StatelessWidget {
  const _GameHeader({
    required this.state,
    required this.showTimer,
    required this.mistakeLimit,
    required this.onBack,
    required this.onPause,
  });

  final GameUiState state;
  final bool showTimer;
  final int mistakeLimit;
  final VoidCallback onBack;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final snapshot = state.snapshot!;
    return Row(
      children: [
        BrutalPressable(
          onTap: onBack,
          padding: const EdgeInsets.all(10),
          child: Icon(Icons.arrow_back, size: 20, color: t.ink),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                difficultyLabel(context, snapshot.difficulty),
                style: BrutalType.title(t.ink, size: 20),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (snapshot.isDaily) ...[
                    BrutalChip(
                      label: context.l10n.dailyTag,
                      dense: true,
                      color: t.support,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (mistakeLimit > 0)
                    Text(
                      '${context.l10n.mistakes} '
                      '${snapshot.mistakes}/$mistakeLimit',
                      style: BrutalType.label(
                        snapshot.mistakes > 0
                            ? t.danger
                            : t.ink.withValues(alpha: 0.55),
                        size: 10,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (showTimer) ...[
          Text(
            formatDuration(snapshot.elapsedSeconds),
            style: BrutalType.number(t.ink, size: 26),
          ),
          const SizedBox(width: 10),
        ],
        BrutalPressable(
          onTap: onPause,
          padding: const EdgeInsets.all(10),
          child: Icon(
            state.paused ? Icons.play_arrow : Icons.pause,
            size: 20,
            color: t.ink,
          ),
        ),
      ],
    );
  }
}

class _PauseVeil extends StatelessWidget {
  const _PauseVeil({required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return GestureDetector(
      onTap: onResume,
      child: Container(
        color: t.paper,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.pause,
              style: BrutalType.wordmark(t.ink, size: 34),
            ),
            const SizedBox(height: 18),
            BrutalButton(
              label: context.l10n.resume,
              icon: Icons.play_arrow,
              color: t.accent,
              onTap: onResume,
            ),
          ],
        ),
      ),
    );
  }
}

class _HintBanner extends StatelessWidget {
  const _HintBanner({
    required this.hint,
    required this.animate,
    required this.onPlace,
    required this.onDismiss,
  });

  final Hint hint;
  final bool animate;
  final VoidCallback onPlace;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final l10n = context.l10n;
    final isMistake = hint.kind == HintKind.mistake;
    final cell = Units.nameOf(hint.index);

    final banner = BrutalSurface(
      color: isMistake ? t.danger : t.support,
      offset: 4,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isMistake
                ? l10n.hintMistakeTitle
                : techniqueLabel(context, hint.technique),
            style: BrutalType.label(isMistake ? t.paper : t.ink, size: 11),
          ),
          const SizedBox(height: 6),
          Text(
            isMistake
                ? l10n.hintMistakeBody(cell)
                : l10n.hintPlaceBody('${hint.digit}', cell),
            style: BrutalType.body(isMistake ? t.paper : t.ink, size: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!isMistake) ...[
                Expanded(
                  child: BrutalButton(
                    label: l10n.hintPlace,
                    dense: true,
                    expand: true,
                    color: t.accent,
                    onTap: onPlace,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: BrutalButton(
                  label: l10n.hintDismiss,
                  dense: true,
                  expand: true,
                  onTap: onDismiss,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return animate
        ? banner.animate().fadeIn(duration: 160.ms).slideY(begin: 0.2, end: 0)
        : banner;
  }
}

class _EndOverlay extends ConsumerWidget {
  const _EndOverlay({
    required this.won,
    required this.animate,
    required this.onHome,
    required this.onAgain,
  });

  final bool won;
  final bool animate;
  final VoidCallback onHome;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.brutal;
    final l10n = context.l10n;
    final snapshot = ref.watch(gameProvider).snapshot!;
    final stats = ref.watch(statsProvider)[snapshot.difficulty];
    final isRecord =
        won &&
        stats.bestSeconds > 0 &&
        snapshot.elapsedSeconds <= stats.bestSeconds;

    final card = Container(
      color: t.paper.withValues(alpha: 0.94),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: BrutalSurface(
          color: won ? t.accent : t.surface,
          offset: 8,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                won ? l10n.solved : l10n.gameOver,
                style: BrutalType.wordmark(won ? t.onAccent : t.ink, size: 40),
              ),
              const SizedBox(height: 6),
              Text(
                won
                    ? difficultyLabel(context, snapshot.difficulty)
                    : l10n.gameOverBody,
                style: BrutalType.label(
                  (won ? t.onAccent : t.ink).withValues(alpha: 0.7),
                  size: 11,
                ),
              ),
              const SizedBox(height: 20),
              _EndStat(
                label: l10n.yourTime,
                value: formatDuration(snapshot.elapsedSeconds),
                onAccent: won,
              ),
              _EndStat(
                label: l10n.mistakes,
                value: '${snapshot.mistakes}',
                onAccent: won,
              ),
              _EndStat(
                label: l10n.hintsLabel,
                value: '${snapshot.hintsUsed}',
                onAccent: won,
              ),
              if (isRecord) ...[
                const SizedBox(height: 12),
                BrutalChip(
                  label: l10n.newRecord,
                  icon: Icons.emoji_events,
                  color: t.danger,
                  textColor: t.paper,
                ),
              ],
              const SizedBox(height: 22),
              if (won)
                BrutalButton(
                  label: l10n.share,
                  icon: Icons.ios_share,
                  expand: true,
                  onTap: () => SharePlus.instance.share(
                    ShareParams(
                      text: l10n.shareResult(
                        difficultyLabel(context, snapshot.difficulty),
                        formatDuration(snapshot.elapsedSeconds),
                        '${snapshot.mistakes}',
                        '${snapshot.hintsUsed}',
                      ),
                    ),
                  ),
                ),
              if (won) const SizedBox(height: 10),
              BrutalButton(
                label: l10n.playAgain,
                icon: Icons.refresh,
                expand: true,
                onTap: onAgain,
              ),
              const SizedBox(height: 10),
              BrutalButton(
                label: l10n.home,
                icon: Icons.home_outlined,
                expand: true,
                onTap: onHome,
              ),
            ],
          ),
        ),
      ),
    );

    return animate
        ? card
              .animate()
              .fadeIn(duration: 240.ms)
              .scaleXY(
                begin: 0.94,
                end: 1,
                duration: 260.ms,
                curve: Curves.easeOutBack,
              )
        : card;
  }
}

class _EndStat extends StatelessWidget {
  const _EndStat({
    required this.label,
    required this.value,
    required this.onAccent,
  });

  final String label;
  final String value;
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final color = onAccent ? t.onAccent : t.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: BrutalType.label(color.withValues(alpha: 0.7))),
          const SizedBox(width: 10),
          Expanded(
            child: Container(height: 2, color: color.withValues(alpha: 0.25)),
          ),
          const SizedBox(width: 10),
          Text(value, style: BrutalType.number(color, size: 22)),
        ],
      ),
    );
  }
}
