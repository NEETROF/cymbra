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

typedef KeysColors = ({Color bed, Color white, Color black});

/// Two octaves of piano keys, cut by the bottom of the area.
///
/// Drawings: `Refonte-premier-lancement-*`.
class KeysPainter extends CustomPainter {
  const KeysPainter({required this.colors});

  final KeysColors colors;

  static const _whites = 14;

  /// White keys, within an octave from C, that a black key follows.
  static const _sharps = {0, 1, 3, 4, 5};

  @override
  void paint(Canvas canvas, Size size) {
    final pitch = size.width / _whites;
    final top = size.height * .12;
    final length = size.height - top + 6;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = colors.bed);
    final white = Paint()..color = colors.white;
    final black = Paint()..color = colors.black;
    for (var i = 0; i < _whites; i++) {
      _key(canvas, white, pitch * i + .7, top, pitch - 1.4, length, pitch / 10);
    }
    for (var i = 0; i < _whites; i++) {
      if (!_sharps.contains(i % 7)) continue;
      final left = pitch * (i + 1 - .29);
      _key(
        canvas,
        black,
        left,
        top - 2,
        pitch * .58,
        length * .62,
        pitch * .08,
      );
    }
  }

  static void _key(
    Canvas canvas,
    Paint paint,
    double left,
    double top,
    double width,
    double height,
    double radius,
  ) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      Radius.circular(radius),
    ),
    paint,
  );

  @override
  bool shouldRepaint(KeysPainter old) => old.colors != colors;
}

typedef DrumKitColors = ({
  Color paper,
  Color shell,
  Color rim,
  Color head,
  Color cymbal,
  Color cymbalEdge,
  Color cymbalBell,
  Color stand,
});

/// A drum kit seen from the front, as large as the area allows, cut by its
/// bottom.
///
/// Drawings: `Refonte-premier-lancement-*` and, with a tom and the crash cymbal
/// on the left, `Refonte-instrument-propose-*`.
class DrumKitDrawingPainter extends CustomPainter {
  const DrumKitDrawingPainter({required this.colors, this.tom = false});

  final bool tom;
  final DrumKitColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    // Every length below is a multiple of this one.
    final unit = math.min(size.width / 98, size.height * .0224);
    final bass = Offset(size.width / 2 + 2 * unit, size.height - 9.374 * unit);
    final stand = Paint()
      ..color = colors.stand
      ..strokeWidth = unit;

    void disc(Offset centre, double rx, double ry, Color color) =>
        canvas.drawOval(
          Rect.fromCenter(
            center: centre,
            width: 2 * rx * unit,
            height: 2 * ry * unit,
          ),
          Paint()..color = color,
        );
    void leg(Offset top) =>
        canvas.drawLine(top, Offset(top.dx, size.height + unit), stand);
    void cymbal(double dx, double dy, double rx) {
      final centre = bass + Offset(dx, dy) * unit;
      leg(centre);
      disc(centre + Offset(0, .8 * unit), rx, rx / 5, colors.cymbalEdge);
      disc(centre, rx, rx / 5, colors.cymbal);
      disc(centre - Offset(0, .3 * unit), rx / 5, rx * .07, colors.cymbalBell);
    }

    void drum(double dx, double dy, double rx, double height, double inset) {
      final centre = bass + Offset(dx, dy) * unit;
      final ry = rx * .26;
      final shell = Path()
        ..moveTo(centre.dx - rx * unit, centre.dy)
        ..relativeLineTo(0, height * unit)
        ..relativeArcToPoint(
          Offset(2 * rx * unit, 0),
          radius: Radius.elliptical(rx * unit, ry * unit),
          clockwise: false,
        )
        ..relativeLineTo(0, -height * unit)
        ..close();
      canvas
        ..drawPath(shell, Paint()..color = colors.shell)
        ..drawPath(
          shell,
          Paint()
            ..color = colors.paper
            ..style = PaintingStyle.stroke
            ..strokeWidth = unit / 2,
        );
      disc(centre, rx, ry, colors.rim);
      disc(centre, rx - inset, ry - .45, colors.head);
    }

    cymbal(tom ? -20 : 31, tom ? -27.375 : -26.375, tom ? 10.5 : 12);
    cymbal(-38, -11.375, 9);
    disc(bass, 17.5, 17.5, colors.shell);
    disc(bass, 16, 16, colors.rim);
    disc(bass, 15.4, 15.4, colors.head);
    disc(bass, 3.85, 3.85, colors.shell.withValues(alpha: .85));
    if (tom) drum(0, -23, 7, 7.5, .7);
    leg(bass + const Offset(-23.5, -4.375) * unit);
    drum(-23.5, -3.375, 9, 6, .7);
  }

  @override
  bool shouldRepaint(DrumKitDrawingPainter old) =>
      old.tom != tom || old.colors != colors;
}
