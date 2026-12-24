import 'package:flutter/material.dart';

import 'tokens.dart';

/// Type scale.
///
/// Everything is system-font: the app ships no font files and asks for no
/// network permission, so weight, tracking and case do the work instead of a
/// downloaded typeface. Heavy weights with negative tracking read as a
/// brutalist wordmark; wide tracking on small caps reads as a label.
class BrutalType {
  BrutalType._();

  /// Android maps this to its bundled monospace face, which keeps every digit
  /// the same width — essential in a grid.
  static const String mono = 'monospace';

  static TextStyle wordmark(Color color, {double size = 44}) => TextStyle(
    color: color,
    fontSize: size,
    fontWeight: FontWeight.w900,
    letterSpacing: -2,
    height: 0.95,
  );

  static TextStyle title(Color color, {double size = 22}) => TextStyle(
    color: color,
    fontSize: size,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.6,
    height: 1.05,
  );

  static TextStyle label(Color color, {double size = 12}) => TextStyle(
    color: color,
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.6,
    height: 1.1,
  );

  static TextStyle body(Color color, {double size = 14}) => TextStyle(
    color: color,
    fontSize: size,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );

  static TextStyle digit(Color color, {double size = 24}) => TextStyle(
    color: color,
    fontSize: size,
    fontFamily: mono,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  static TextStyle number(Color color, {double size = 34}) => TextStyle(
    color: color,
    fontSize: size,
    fontFamily: mono,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    height: 1,
  );
}

ThemeData buildBrutalTheme(BrutalPalette palette, Brightness brightness) {
  final tokens = palette.tokens(brightness);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: tokens.paper,
    canvasColor: tokens.paper,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: tokens.onAccent,
      secondary: tokens.support,
      onSecondary: tokens.onSupport,
      error: tokens.danger,
      onError: tokens.onDanger,
      surface: tokens.surface,
      onSurface: tokens.ink,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tokens.ink,
      selectionColor: tokens.accent,
      selectionHandleColor: tokens.ink,
    ),
    extensions: [tokens],
  );
}
