import 'package:flutter/material.dart';

/// The whole visual language in one place.
///
/// Neo-brutalism here means three rules, applied without exception: a 3px ink
/// border on anything interactive, a hard offset shadow with zero blur, and
/// flat blocks of colour. No gradients, no glows, no soft corners. Widgets read
/// these tokens instead of hard-coding colours, which is what keeps the five
/// palettes swappable at runtime.
@immutable
class BrutalTokens extends ThemeExtension<BrutalTokens> {
  const BrutalTokens({
    required this.paper,
    required this.ink,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.info,
    required this.support,
    required this.muted,
    required this.surface,
    required this.onDanger,
    required this.onSupport,
  });

  /// Page background.
  final Color paper;

  /// Borders, shadows and text. The one colour that never bends.
  final Color ink;

  /// Selection and primary actions.
  final Color accent;

  /// Text drawn on top of [accent].
  final Color onAccent;

  /// Conflicts and mistakes.
  final Color danger;

  /// Digits the player entered, as opposed to the given clues.
  final Color info;

  /// Secondary highlight: notes, streaks, daily marks.
  final Color support;

  /// Peer highlighting and disabled states.
  final Color muted;

  /// Cards sitting on top of [paper].
  final Color surface;

  /// Text drawn on top of [danger] and [support]. Ink will not do: it turns
  /// light in dark mode while those two colours stay the same.
  final Color onDanger;
  final Color onSupport;

  /// The readable text colour for any fill a widget may be given.
  Color on(Color? fill) {
    if (fill == accent) return onAccent;
    if (fill == danger) return onDanger;
    if (fill == support) return onSupport;
    return ink;
  }

  static const double border = 3;
  static const double hairline = 1.4;
  static const double boxLine = 3;
  static const double frame = 4;
  static const double shadow = 4;
  static const double radius = 2;

  /// The signature hard shadow. Zero blur is the entire point.
  List<BoxShadow> shadowAt([double offset = shadow]) => [
    BoxShadow(color: ink, offset: Offset(offset, offset), blurRadius: 0),
  ];

  @override
  BrutalTokens copyWith({
    Color? paper,
    Color? ink,
    Color? accent,
    Color? onAccent,
    Color? danger,
    Color? info,
    Color? support,
    Color? muted,
    Color? surface,
    Color? onDanger,
    Color? onSupport,
  }) {
    return BrutalTokens(
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      support: support ?? this.support,
      muted: muted ?? this.muted,
      surface: surface ?? this.surface,
      onDanger: onDanger ?? this.onDanger,
      onSupport: onSupport ?? this.onSupport,
    );
  }

  @override
  BrutalTokens lerp(ThemeExtension<BrutalTokens>? other, double t) {
    if (other is! BrutalTokens) return this;
    return BrutalTokens(
      paper: Color.lerp(paper, other.paper, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      support: Color.lerp(support, other.support, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      onSupport: Color.lerp(onSupport, other.onSupport, t)!,
    );
  }
}

/// A named colour set the player can pick in Settings.
class BrutalPalette {
  const BrutalPalette({
    required this.id,
    required this.label,
    required this.accent,
    required this.danger,
    required this.info,
    required this.support,
    Color? darkInfo,
    this.onAccent = const Color(0xFF0A0A0A),
    this.lightPaper = const Color(0xFFF4F1EA),
    this.lightInk = const Color(0xFF0A0A0A),
    this.lightSurface = const Color(0xFFFFFFFF),
    this.darkPaper = const Color(0xFF12110F),
    this.darkInk = const Color(0xFFF4F1EA),
    this.darkSurface = const Color(0xFF1D1B18),
  }) : darkInfo = darkInfo ?? info;

  final String id;
  final String label;
  final Color accent;
  final Color onAccent;
  final Color danger;
  final Color info;

  /// [info] is drawn straight on the board, so it has to stand out from two very
  /// different surfaces. Palettes whose colour only works on one set both.
  final Color darkInfo;

  final Color support;
  final Color lightPaper;
  final Color lightInk;
  final Color lightSurface;
  final Color darkPaper;
  final Color darkInk;
  final Color darkSurface;

  BrutalTokens tokens(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final ink = dark ? darkInk : lightInk;
    return BrutalTokens(
      paper: dark ? darkPaper : lightPaper,
      ink: ink,
      accent: accent,
      onAccent: onAccent,
      danger: danger,
      info: dark ? darkInfo : info,
      support: support,
      onDanger: _readableOn(danger),
      onSupport: _readableOn(support),
      muted: ink.withValues(alpha: 0.08),
      surface: dark ? darkSurface : lightSurface,
    );
  }

  /// Black or white, whichever has the higher WCAG contrast on [fill].
  static Color _readableOn(Color fill) {
    const dark = Color(0xFF0A0A0A);
    const light = Color(0xFFFFFFFF);
    final l = fill.computeLuminance();
    final onDark = (l + 0.05) / (dark.computeLuminance() + 0.05);
    final onLight = 1.05 / (l + 0.05);
    return onDark >= onLight ? dark : light;
  }

  /// Swatches shown on the palette picker.
  List<Color> get swatch => [accent, info, danger, support];
}

class BrutalPalettes {
  BrutalPalettes._();

  static const acid = BrutalPalette(
    id: 'acid',
    label: 'ACID',
    accent: Color(0xFFC6F432),
    danger: Color(0xFFFF5C4D),
    info: Color(0xFF2B4CF2),
    darkInfo: Color(0xFF8FA2FF),
    support: Color(0xFFFFC93C),
  );

  static const riso = BrutalPalette(
    id: 'riso',
    label: 'RISO',
    accent: Color(0xFFFF48B0),
    danger: Color(0xFFE8443A),
    info: Color(0xFF1B3BE0),
    darkInfo: Color(0xFF8C9EFF),
    support: Color(0xFF00C2A8),
  );

  static const terminal = BrutalPalette(
    id: 'terminal',
    label: 'TERMINAL',
    accent: Color(0xFF33FF77),
    danger: Color(0xFFFF3355),
    info: Color(0xFF006E85),
    darkInfo: Color(0xFF00D8FF),
    support: Color(0xFFFFE066),
    lightPaper: Color(0xFFE9EFE7),
    lightInk: Color(0xFF06140B),
    lightSurface: Color(0xFFF7FBF6),
    darkPaper: Color(0xFF050A06),
    darkInk: Color(0xFF9BFFC0),
    darkSurface: Color(0xFF0B160D),
  );

  static const newsprint = BrutalPalette(
    id: 'newsprint',
    label: 'NEWSPRINT',
    accent: Color(0xFFE0E0E0),
    danger: Color(0xFFD62828),
    info: Color(0xFF333333),
    darkInfo: Color(0xFFA8A8A8),
    support: Color(0xFF9E9E9E),
    lightPaper: Color(0xFFEDEAE3),
    lightSurface: Color(0xFFFBFAF7),
  );

  static const blueprint = BrutalPalette(
    id: 'blueprint',
    label: 'BLUEPRINT',
    accent: Color(0xFF6FE3FF),
    danger: Color(0xFFFF8A5B),
    info: Color(0xFF1F5FD0),
    darkInfo: Color(0xFFFFFFFF),
    support: Color(0xFFB8C6FF),
    lightPaper: Color(0xFFE6ECF7),
    lightInk: Color(0xFF0B2A5B),
    lightSurface: Color(0xFFF6F9FF),
    darkPaper: Color(0xFF07203F),
    darkInk: Color(0xFFDCE9FF),
    darkSurface: Color(0xFF0D2F58),
  );

  static const all = <BrutalPalette>[
    acid,
    riso,
    terminal,
    newsprint,
    blueprint,
  ];

  static BrutalPalette byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => acid);
}

extension BrutalContext on BuildContext {
  BrutalTokens get brutal => Theme.of(this).extension<BrutalTokens>()!;
}
