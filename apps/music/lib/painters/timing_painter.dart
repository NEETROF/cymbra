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

import 'package:flutter/material.dart';

/// Strokes around the beat, early on the left and late on the right, over the
/// bands of what counts as perfect, then as good.
class StrokesPainter extends CustomPainter {
  const StrokesPainter({
    required this.offsets,
    required this.perfectMs,
    required this.goodMs,
    required this.rangeMs,
    required this.stroke,
    required this.off,
    required this.onBeat,
    required this.strokeWidth,
  });

  final List<double> offsets;
  final double perfectMs;
  final double goodMs;

  /// Distance at both ends.
  final double rangeMs;
  final Color stroke;

  /// A stroke out of the good band.
  final Color off;
  final Color onBeat;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double ms) =>
        size.width / 2 + (ms / rangeMs).clamp(-1, 1) * size.width / 2;
    void band(double ms, double alpha) => canvas.drawRect(
      Rect.fromLTRB(x(-ms), 0, x(ms), size.height),
      Paint()..color = onBeat.withValues(alpha: alpha),
    );
    band(goodMs, .09);
    band(perfectMs, .14);
    canvas.drawLine(
      Offset(x(0), 0),
      Offset(x(0), size.height),
      Paint()
        ..color = onBeat
        ..strokeWidth = 1.6,
    );
    final height = size.height * .43;
    for (final offset in offsets) {
      final late = offset.abs() > goodMs;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x(offset), size.height / 2),
            width: strokeWidth,
            height: height,
          ),
          const Radius.circular(1.2),
        ),
        Paint()..color = late ? off : stroke.withValues(alpha: .62),
      );
    }
  }

  @override
  bool shouldRepaint(StrokesPainter old) =>
      old.offsets != offsets || old.stroke != stroke || old.off != off;
}

/// A bar with a tinted part and a needle: how far one note is from its place.
/// Positions go from 0 to 1.
class GaugePainter extends CustomPainter {
  const GaugePainter({
    required this.from,
    required this.to,
    required this.needle,
    this.centre,
    required this.track,
    required this.good,
    required this.error,
    required this.needleWidth,
  });

  final double from;
  final double to;
  final double needle;

  /// Where the note was expected.
  final double? centre;
  final Color track;
  final Color good;
  final Color error;
  final double needleWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 4),
    );
    canvas
      ..drawRRect(bar, Paint()..color = track)
      ..save()
      ..clipRRect(bar)
      ..drawRect(
        Rect.fromLTRB(from * size.width, 0, to * size.width, size.height),
        Paint()..color = good.withValues(alpha: .3),
      )
      ..restore();
    void line(double at, double over, double width, Color color) =>
        canvas.drawLine(
          Offset(at * size.width, -over),
          Offset(at * size.width, size.height + over),
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
    if (centre case final at?) line(at, 3, needleWidth / 2, good);
    line(needle, 5, needleWidth, error);
  }

  @override
  bool shouldRepaint(GaugePainter old) =>
      old.needle != needle || old.from != from || old.track != track;
}

/// A dashed ring: something that was not struck.
class DashedRingPainter extends CustomPainter {
  const DashedRingPainter({required this.color, required this.width});

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    const dashes = 20;
    const turn = 6.283185307179586 / dashes;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * turn, turn * .55, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedRingPainter old) =>
      old.color != color || old.width != width;
}
