import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';
import 'backup_actions.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.brutal;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrutalTopBar(
                title: l10n.settings,
                onBack: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 22),

              BrutalSectionTitle(l10n.appearance),
              Text(l10n.themeMode, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              BrutalSegmented<ThemeMode>(
                values: const [
                  ThemeMode.light,
                  ThemeMode.dark,
                  ThemeMode.system,
                ],
                labels: [l10n.themeLight, l10n.themeDark, l10n.themeSystem],
                selected: settings.themeMode,
                onChanged: (mode) =>
                    controller.update((s) => s.copyWith(themeMode: mode)),
              ),
              const SizedBox(height: 18),
              Text(l10n.palette, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              _PalettePicker(
                selected: settings.paletteId,
                onPick: (id) =>
                    controller.update((s) => s.copyWith(paletteId: id)),
              ),

              const SizedBox(height: 28),
              BrutalSectionTitle(l10n.gameplay),
              Text(l10n.mistakeLimit, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              BrutalSegmented<int>(
                values: const [0, 3, 5],
                labels: [l10n.off, '3', '5'],
                selected: settings.mistakeLimit,
                onChanged: (limit) =>
                    controller.update((s) => s.copyWith(mistakeLimit: limit)),
              ),
              const SizedBox(height: 18),
              Text(l10n.board, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              _ToggleStack(
                children: [
                  BrutalToggle(
                    label: l10n.highlightPeers,
                    value: settings.highlightPeers,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(highlightPeers: v)),
                  ),
                  BrutalToggle(
                    label: l10n.highlightSameDigit,
                    value: settings.highlightSameDigit,
                    onChanged: (v) => controller.update(
                      (s) => s.copyWith(highlightSameDigit: v),
                    ),
                  ),
                  BrutalToggle(
                    label: l10n.completionFlashLabel,
                    value: settings.completionFlash,
                    onChanged: (v) => controller.update(
                      (s) => s.copyWith(completionFlash: v),
                    ),
                  ),
                  BrutalToggle(
                    label: l10n.showRemaining,
                    value: settings.showRemaining,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(showRemaining: v)),
                  ),
                  BrutalToggle(
                    label: l10n.showTimer,
                    value: settings.showTimer,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(showTimer: v)),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              Text(l10n.assist, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              _ToggleStack(
                children: [
                  BrutalToggle(
                    label: l10n.autoNotes,
                    value: settings.autoCleanNotes,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(autoCleanNotes: v)),
                  ),
                  BrutalToggle(
                    label: l10n.autoNotesButtonLabel,
                    value: settings.autoNotesButton,
                    onChanged: (v) => controller.update(
                      (s) => s.copyWith(autoNotesButton: v),
                    ),
                  ),
                  BrutalToggle(
                    label: l10n.confirmOnQuitLabel,
                    value: settings.confirmOnQuit,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(confirmOnQuit: v)),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              Text(l10n.feedback, style: BrutalType.label(t.ink, size: 10)),
              const SizedBox(height: 8),
              _ToggleStack(
                children: [
                  BrutalToggle(
                    label: l10n.animationsLabel,
                    value: settings.animations,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(animations: v)),
                  ),
                  BrutalToggle(
                    label: l10n.haptics,
                    value: settings.haptics,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(haptics: v)),
                  ),
                  BrutalToggle(
                    label: l10n.sound,
                    value: settings.sound,
                    onChanged: (v) =>
                        controller.update((s) => s.copyWith(sound: v)),
                  ),
                ],
              ),

              const SizedBox(height: 28),
              BrutalSectionTitle(l10n.language),
              BrutalSegmented<String>(
                values: const ['system', 'en', 'ro'],
                labels: [l10n.langSystem, 'EN', 'RO'],
                selected: settings.localeCode ?? 'system',
                onChanged: (code) => controller.update(
                  (s) => code == 'system'
                      ? s.copyWith(clearLocale: true)
                      : s.copyWith(localeCode: code),
                ),
              ),

              const SizedBox(height: 28),
              BrutalSectionTitle(l10n.data),
              _ActionRow(
                icon: Icons.upload_file,
                label: l10n.exportData,
                body: l10n.exportDataBody,
                onTap: () => BackupActions.export(context, ref),
              ),
              const SizedBox(height: 10),
              _ActionRow(
                icon: Icons.download,
                label: l10n.importData,
                body: l10n.importDataBody,
                onTap: () => BackupActions.import(context, ref),
              ),

              const SizedBox(height: 28),
              BrutalSectionTitle(l10n.about),
              const _VersionRow(),

              const SizedBox(height: 28),
              BrutalSectionTitle(l10n.danger),
              BrutalButton(
                label: l10n.resetStats,
                icon: Icons.delete_forever,
                expand: true,
                color: t.danger,
                onTap: () => _confirmReset(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showBrutalDialog<bool>(
      context: context,
      title: l10n.resetStats,
      body: l10n.resetStatsBody,
      actions: [
        BrutalButton(
          label: l10n.confirm,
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
    if (confirmed != true || !context.mounted) return;
    // Looked up before the first await: leaving the screen half way through
    // must not leave half of the records behind.
    final stats = ref.read(statsProvider.notifier);
    final daily = ref.read(dailyProvider.notifier);
    final activity = ref.read(activityProvider.notifier);
    await Future.wait([stats.reset(), daily.reset(), activity.reset()]);
  }
}

/// Toggles share one outer block with dividers, so seven switches read as one
/// panel rather than seven floating cards.
class _ToggleStack extends StatelessWidget {
  const _ToggleStack({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.ink, width: BrutalTokens.border),
        boxShadow: t.shadowAt(),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              Container(height: 2, color: t.ink.withValues(alpha: 0.15)),
          ],
        ],
      ),
    );
  }
}

class _PalettePicker extends StatelessWidget {
  const _PalettePicker({required this.selected, required this.onPick});

  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Column(
      children: [
        for (final palette in BrutalPalettes.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BrutalPressable(
              onTap: () => onPick(palette.id),
              offset: palette.id == selected ? 4 : 0,
              color: palette.id == selected ? t.accent : t.surface,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      palette.label,
                      style: BrutalType.label(
                        palette.id == selected ? t.onAccent : t.ink,
                        size: 11,
                      ),
                    ),
                  ),
                  // Swatches sit on paper, never on the row fill: the selected
                  // row is painted in the accent, and an accent swatch on an
                  // accent row would simply vanish.
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: t.paper,
                      border: Border.all(color: t.ink, width: 2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final color in palette.swatch)
                          Container(
                            margin: EdgeInsets.only(
                              left: color == palette.swatch.first ? 0 : 5,
                            ),
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: color,
                              border: Border.all(color: t.ink, width: 1.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A labelled block with a short explanation — used for the data actions,
/// where a bare button would not say enough about what is about to happen.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return BrutalPressable(
      onTap: onTap,
      offset: 3,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.accent,
              border: Border.all(color: t.ink, width: BrutalTokens.border),
            ),
            child: Icon(icon, size: 20, color: t.onAccent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: BrutalType.label(t.ink, size: 11)),
                const SizedBox(height: 5),
                Text(
                  body,
                  style: BrutalType.body(
                    t.ink.withValues(alpha: 0.65),
                    size: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VersionRow extends StatefulWidget {
  const _VersionRow();

  @override
  State<_VersionRow> createState() => _VersionRowState();
}

class _VersionRowState extends State<_VersionRow> {
  String _version = '--';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (!mounted) return;
      setState(() => _version = '${info.version} (${info.buildNumber})');
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return BrutalSurface(
      offset: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Text(context.l10n.version, style: BrutalType.label(t.ink, size: 11)),
          const Spacer(),
          Text(_version, style: BrutalType.digit(t.ink, size: 13)),
        ],
      ),
    );
  }
}
