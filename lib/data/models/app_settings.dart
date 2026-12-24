import 'package:flutter/material.dart';

import 'json_read.dart';

/// User preferences. All local, all optional, none of it leaves the device.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.paletteId = 'acid',
    this.mistakeLimit = 3,
    this.highlightPeers = true,
    this.highlightSameDigit = true,
    this.showRemaining = true,
    this.autoCleanNotes = true,
    this.showTimer = true,
    this.haptics = true,
    this.sound = false,
    this.animations = true,
    this.completionFlash = true,
    this.autoNotesButton = false,
    this.confirmOnQuit = true,
    this.localeCode,
  });

  final ThemeMode themeMode;
  final String paletteId;

  /// `0` turns the limit off entirely — a zen run with no fail state.
  final int mistakeLimit;

  final bool highlightPeers;
  final bool highlightSameDigit;
  final bool showRemaining;

  /// Remove a digit from the pencil marks of its peers when it is placed.
  final bool autoCleanNotes;

  final bool showTimer;
  final bool haptics;
  final bool sound;

  /// Motion: the placement pop, the conflict shake, the win choreography.
  /// Off means instant, which some people simply prefer and which also helps
  /// on slow hardware.
  final bool animations;

  /// Flash a row, column or box when it is completed.
  final bool completionFlash;

  /// Show a one-tap "fill every candidate" button in the toolbar. Off by
  /// default: it removes most of the bookkeeping the game is made of.
  final bool autoNotesButton;

  /// Ask before leaving a game in progress.
  final bool confirmOnQuit;

  /// `null` follows the system language.
  final String? localeCode;

  bool get mistakesEnabled => mistakeLimit > 0;

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? paletteId,
    int? mistakeLimit,
    bool? highlightPeers,
    bool? highlightSameDigit,
    bool? showRemaining,
    bool? autoCleanNotes,
    bool? showTimer,
    bool? haptics,
    bool? sound,
    bool? animations,
    bool? completionFlash,
    bool? autoNotesButton,
    bool? confirmOnQuit,
    String? localeCode,
    bool clearLocale = false,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      paletteId: paletteId ?? this.paletteId,
      mistakeLimit: mistakeLimit ?? this.mistakeLimit,
      highlightPeers: highlightPeers ?? this.highlightPeers,
      highlightSameDigit: highlightSameDigit ?? this.highlightSameDigit,
      showRemaining: showRemaining ?? this.showRemaining,
      autoCleanNotes: autoCleanNotes ?? this.autoCleanNotes,
      showTimer: showTimer ?? this.showTimer,
      haptics: haptics ?? this.haptics,
      sound: sound ?? this.sound,
      animations: animations ?? this.animations,
      completionFlash: completionFlash ?? this.completionFlash,
      autoNotesButton: autoNotesButton ?? this.autoNotesButton,
      confirmOnQuit: confirmOnQuit ?? this.confirmOnQuit,
      localeCode: clearLocale ? null : (localeCode ?? this.localeCode),
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'palette': paletteId,
    'mistakeLimit': mistakeLimit,
    'highlightPeers': highlightPeers,
    'highlightSameDigit': highlightSameDigit,
    'showRemaining': showRemaining,
    'autoCleanNotes': autoCleanNotes,
    'showTimer': showTimer,
    'haptics': haptics,
    'sound': sound,
    'animations': animations,
    'completionFlash': completionFlash,
    'autoNotesButton': autoNotesButton,
    'confirmOnQuit': confirmOnQuit,
    'locale': localeCode,
  };

  static AppSettings fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const AppSettings();
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      paletteId: readString(json['palette']) ?? 'acid',
      mistakeLimit: readCount(json['mistakeLimit'], 3),
      highlightPeers: readBool(json['highlightPeers'], true),
      highlightSameDigit: readBool(json['highlightSameDigit'], true),
      showRemaining: readBool(json['showRemaining'], true),
      autoCleanNotes: readBool(json['autoCleanNotes'], true),
      showTimer: readBool(json['showTimer'], true),
      haptics: readBool(json['haptics'], true),
      sound: readBool(json['sound'], false),
      animations: readBool(json['animations'], true),
      completionFlash: readBool(json['completionFlash'], true),
      autoNotesButton: readBool(json['autoNotesButton'], false),
      confirmOnQuit: readBool(json['confirmOnQuit'], true),
      localeCode: readString(json['locale']),
    );
  }
}
