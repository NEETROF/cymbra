// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../theme/picture_colors.dart';

/// How a piano reaches the app: a keyboard tied to the device by a cable, or an
/// upright piano with the device listening beside it.
///
/// Drawings: `Refonte-micro-choix-*`.
class InputPicture extends CustomPainter {
  const InputPicture({
    required this.microphone,
    required this.compact,
    required this.outline,
    required this.waves,
  });

  final bool microphone;

  /// The small picture in the corner of a phone's card, instead of the one
  /// above the words.
  final bool compact;

  /// Cable and edge of the device.
  final Color outline;

  /// What the microphone hears.
  final Color waves;

  static const smallSize = Size(170, 150);
  static const largeSize = Size(658, 350);

  @override
  void paint(Canvas canvas, Size size) {
    final drawn = compact ? smallSize : largeSize;
    canvas.clipRect(Offset.zero & size);
    // The instrument stands on the bottom edge, as large as the height allows;
    // it takes at most two thirds of the drawn width, plus a margin.
    final scale = compact
        ? 1.0
        : math.min(size.height / drawn.height, size.width / (drawn.width * .7));
    canvas
      ..translate(size.width / 2, size.height)
      ..scale(scale)
      ..translate(-drawn.width / 2, -drawn.height);
    if (microphone) {
      compact ? _uprightSmall(canvas) : _uprightLarge(canvas);
    } else {
      compact ? _cableSmall(canvas) : _cableLarge(canvas);
    }
  }

  void _box(
    Canvas canvas,
    double x,
    double y,
    double width,
    double height,
    double radius,
    Color color, {
    bool outlined = false,
  }) {
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, width, height),
      Radius.circular(radius),
    );
    canvas.drawRRect(box, Paint()..color = color);
    if (outlined) canvas.drawRRect(box, _line(3, outline));
  }

  Paint _line(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width
    ..color = color;

  /// White keys from [x], one every [step], then the black ones between them.
  void _keys(
    Canvas canvas, {
    required int count,
    required double x,
    required double y,
    required double step,
    required Size white,
    required Size black,
    required double radius,
    required double blackRadius,
  }) {
    for (var i = 0; i < count; i++) {
      _box(
        canvas,
        x + i * step,
        y,
        white.width,
        white.height,
        radius,
        PictureColors.ivory,
      );
    }
    final gap = step - white.width;
    for (var i = 0; i < count - 1; i++) {
      // No black key after an E or a B.
      if (i % 7 == 2 || i % 7 == 6) continue;
      _box(
        canvas,
        x + (i + 1) * step - gap / 2 - black.width / 2,
        y,
        black.width,
        black.height,
        blackRadius,
        PictureColors.ebony,
      );
    }
  }

  void _cableLarge(Canvas canvas) {
    _box(canvas, 114, 154, 430, 216, 12, PictureColors.casing);
    _keys(
      canvas,
      count: 14,
      x: 128.8,
      y: 180,
      step: 28.714,
      white: const Size(27.11, 196),
      black: const Size(17.23, 101.92),
      radius: 3,
      blackRadius: 2,
    );
    canvas.drawPath(
      Path()
        ..moveTo(494, 154)
        ..cubicTo(494, 42, 350.5, 119, 294.6, 70),
      _line(5, outline),
    );
    _box(canvas, 217.2, 24.5, 77.4, 91, 8, PictureColors.glass, outlined: true);
  }

  void _cableSmall(Canvas canvas) {
    _box(canvas, 7, 66, 156, 104, 12, PictureColors.casing);
    _keys(
      canvas,
      count: 14,
      x: 21.8,
      y: 92,
      step: 9.143,
      white: const Size(7.54, 84),
      black: const Size(5.49, 43.68),
      radius: 3,
      blackRadius: 2,
    );
    canvas.drawPath(
      Path()
        ..moveTo(113, 66)
        ..cubicTo(113, 18, 92.8, 51, 72.52, 30),
      _line(5, outline),
    );
    _box(
      canvas,
      44.44,
      10.5,
      28.08,
      39,
      8,
      PictureColors.glass,
      outlined: true,
    );
  }

  void _uprightLarge(Canvas canvas) {
    _box(canvas, 124, 56, 266.6, 350, 10, PictureColors.wood);
    _box(canvas, 114, 42, 286.6, 24.5, 5, PictureColors.darkWood);
    _box(canvas, 114, 217, 286.6, 175, 4, PictureColors.darkWood);
    _keys(
      canvas,
      count: 12,
      x: 129.8,
      y: 245,
      step: 21.383,
      white: const Size(19.78, 140),
      black: const Size(12.83, 59.5),
      radius: 2,
      blackRadius: 0,
    );
    _box(canvas, 468.4, 147, 48, 175, 9, PictureColors.glass, outlined: true);
    _waves(canvas, 458.4, 234.5, const [30, 48, 66], 17, 5);
  }

  void _uprightSmall(Canvas canvas) {
    _box(canvas, 13, 24, 71.76, 150, 10, PictureColors.wood);
    _box(canvas, 3, 18, 91.76, 10.5, 5, PictureColors.darkWood);
    _box(canvas, 3, 93, 91.76, 75, 4, PictureColors.darkWood);
    _keys(
      canvas,
      count: 12,
      x: 18.8,
      y: 105,
      step: 5.147,
      white: const Size(3.55, 60),
      black: const Size(3.09, 25.5),
      radius: 2,
      blackRadius: 0,
    );
    _box(canvas, 130.28, 69, 28, 63, 9, PictureColors.glass, outlined: true);
    _waves(canvas, 122.28, 100.5, const [12, 20], 10, 3.5);
  }

  /// Arcs on the left of the device, fainter as they go.
  void _waves(
    Canvas canvas,
    double x,
    double y,
    List<double> radii,
    double step,
    double width,
  ) {
    for (final (index, radius) in radii.indexed) {
      final half = radius * .6;
      canvas.drawPath(
        Path()
          ..moveTo(x - index * step, y - half)
          ..arcToPoint(
            Offset(x - index * step, y + half),
            radius: Radius.circular(radius),
            clockwise: false,
          ),
        _line(width, waves.withValues(alpha: 1 - index * .25)),
      );
    }
  }

  @override
  bool shouldRepaint(InputPicture old) =>
      old.microphone != microphone ||
      old.compact != compact ||
      old.outline != outline ||
      old.waves != waves;
}
