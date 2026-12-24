import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/backup.dart';
import '../../state/providers.dart';
import '../../theme/brutal_theme.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets/brutal_widgets.dart';
import '../../utils/format.dart';

/// Export and import, wired to the system file picker.
///
/// Export uses the platform "save as" flow rather than writing to a fixed
/// folder: Android hands the player a real directory chooser that opens on
/// Downloads by default, and the app needs no storage permission to use it.
class BackupActions {
  BackupActions._();

  static Future<void> export(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final service = ref.read(backupServiceProvider);

    String? version;
    try {
      final info = await PackageInfo.fromPlatform();
      version = '${info.version}+${info.buildNumber}';
    } catch (_) {
      // Version is a nicety in the file header, not a reason to fail an export.
    }

    final bytes = Uint8List.fromList(
      utf8.encode(service.export(appVersion: version)),
    );
    final name = service.fileName();

    Uri? saved;
    try {
      saved = await FilePicker.saveFile(
        dialogTitle: l10n.exportData,
        fileName: name,
        bytes: bytes,
        mimeType: 'application/json',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
    } catch (_) {
      if (context.mounted) _toast(context, l10n.exportFailed, error: true);
      return;
    }

    if (!context.mounted) return;
    if (saved == null) {
      _toast(context, l10n.exportCancelled);
      return;
    }
    _toast(context, l10n.exportDone(name));
  }

  static Future<void> import(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final service = ref.read(backupServiceProvider);

    final String source;
    try {
      final picked = await FilePicker.pickFile(dialogTitle: l10n.importData);
      if (picked == null) return;
      source = utf8.decode(await picked.readAsBytes());
    } catch (_) {
      if (context.mounted) _toast(context, l10n.importUnreadable, error: true);
      return;
    }

    final report = service.inspect(source);
    if (!context.mounted) return;

    switch (report.status) {
      case BackupStatus.wrongApp:
        _toast(context, l10n.importWrongApp, error: true);
        return;
      case BackupStatus.tooNew:
        _toast(context, l10n.importTooNew, error: true);
        return;
      case BackupStatus.notJson:
        _toast(context, l10n.importUnreadable, error: true);
        return;
      case BackupStatus.ok:
      case BackupStatus.empty:
        break;
    }

    // Import replaces everything, so it gets the same treatment as a delete.
    final confirmed = await showBrutalDialog<bool>(
      context: context,
      title: l10n.importTitle,
      body: l10n.importBody(report.days, report.games),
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

    // The container outlives this screen. Leaving Settings during the import
    // must not keep the old state alive, or the next settings change would
    // write it straight over the restored data.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await service.import(source);
    } catch (_) {
      if (context.mounted) _toast(context, l10n.importUnreadable, error: true);
      return;
    } finally {
      reloadEverything(container);
    }
    if (!context.mounted) return;
    _toast(context, l10n.importDone);
  }

  /// Every controller re-reads from storage. Called after an import swaps the
  /// contents of all the boxes underneath them.
  static void reloadEverything(ProviderContainer ref) {
    ref.read(settingsProvider.notifier).refresh();
    ref.read(statsProvider.notifier).refresh();
    ref.read(dailyProvider.notifier).refresh();
    ref.read(activityProvider.notifier).refresh();
    ref.invalidate(savedSnapshotProvider);
  }

  static void _toast(
    BuildContext context,
    String message, {
    bool error = false,
  }) {
    final t = context.brutal;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: error ? t.danger : t.ink,
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
          duration: const Duration(seconds: 4),
          content: Text(
            message,
            style: BrutalType.label(error ? t.onDanger : t.paper, size: 10),
          ),
        ),
      );
  }
}
