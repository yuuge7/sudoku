// Throwaway generator for the launcher icon. Run with:
//   flutter test tool/generate_icons.dart
// It paints the mark with dart:ui and writes the mipmap PNGs, so the repo
// carries no design-tool dependency and the icon can be regenerated from code.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const _ink = ui.Color(0xFF0A0A0A);
const _paper = ui.Color(0xFFF4F1EA);
const _lime = ui.Color(0xFFC6F432);

/// Paints the mark on a [size] x [size] canvas.
///
/// [inset] leaves the safe margin an adaptive icon needs (the launcher may
/// crop up to a quarter of each edge).
Future<ui.Image> render(
  int size, {
  bool transparent = false,
  double inset = 0,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final full = size.toDouble();

  if (!transparent) {
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, full, full),
      ui.Paint()..color = _ink,
    );
  }

  final board = full * (1 - inset * 2);
  final origin = full * inset;
  final cell = board / 3;

  // Three filled blocks read as a Sudoku grid even at 48px.
  final filled = <(int, int, ui.Color)>[(0, 0, _lime), (2, 2, _lime)];
  for (final (col, row, color) in filled) {
    canvas.drawRect(
      ui.Rect.fromLTWH(origin + col * cell, origin + row * cell, cell, cell),
      ui.Paint()..color = color,
    );
  }

  final stroke = ui.Paint()
    ..color = _paper
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = full * 0.045;
  for (var i = 0; i <= 3; i++) {
    canvas.drawLine(
      ui.Offset(origin + i * cell, origin),
      ui.Offset(origin + i * cell, origin + board),
      stroke,
    );
    canvas.drawLine(
      ui.Offset(origin, origin + i * cell),
      ui.Offset(origin + board, origin + i * cell),
      stroke,
    );
  }

  return recorder.endRecording().toImage(size, size);
}

Future<void> write(String path, ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path)..createSync(recursive: true);
  file.writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  test('generate launcher icons', () async {
    const res = 'android/app/src/main/res';
    const sizes = {
      'mipmap-mdpi': 48,
      'mipmap-hdpi': 72,
      'mipmap-xhdpi': 96,
      'mipmap-xxhdpi': 144,
      'mipmap-xxxhdpi': 192,
    };

    for (final entry in sizes.entries) {
      await write(
        '$res/${entry.key}/ic_launcher.png',
        await render(entry.value, inset: 0.08),
      );
      // Adaptive foreground: same mark, smaller, on transparency.
      await write(
        '$res/${entry.key}/ic_launcher_foreground.png',
        await render(
          (entry.value * 2.25).round(),
          transparent: true,
          inset: 0.28,
        ),
      );
    }

    // Splash mark, drawn on transparency so the launch theme colour shows.
    await write(
      '$res/drawable/splash_mark.png',
      await render(384, transparent: true, inset: 0.08),
    );
  });
}
