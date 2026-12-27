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

import 'package:flutter/material.dart';

import '../theme/cymbra_type.dart';

/// Three quarter notes on a staff, numbered: second, first, third. The first
/// one is the highest note.
class PodiumPainter extends CustomPainter {
  const PodiumPainter({
    required this.count,
    required this.first,
    required this.others,
    required this.line,
    required this.figure,
    required this.compact,
  });

  /// How many places are held, from 0 to 3.
  final int count;
  final Color first;
  final Color others;
  final Color line;
  final Color figure;
  final bool compact;

  /// Height the drawing gives to the notes, above the names.
  double get _drawnHeight => compact ? 132 : 276;

  @override
  void paint(Canvas canvas, Size size) {
    // Smaller than drawn: everything shrinks. Taller: the staff opens a little
    // and moves down, as between the desktop and the tablet drawings.
    final scale = math.min(1.0, size.height / _drawnHeight);
    final extra = math.max(0.0, size.height - _drawnHeight);
    final space = (compact ? 11 : math.min(24.0, 18 + extra * 4 / 72)) * scale;
    final middle = (compact ? 86 + extra * .55 : 148 + extra * 52 / 72) * scale;
    final radius = (compact ? 17 : 32) * scale;
    final stem = (compact ? 44 : 86) * scale;
    final margin = compact ? 12.0 : 22.0;

    final staffPaint = Paint()
      ..color = line
      ..strokeWidth = 1.4;
    for (var i = -2; i <= 2; i++) {
      final y = middle + i * space;
      canvas.drawLine(
        Offset(margin, y),
        Offset(size.width - margin, y),
        staffPaint,
      );
    }
    // Place, across, and height counted in half spaces from the middle line.
    const notes = [(1, .2, 1), (0, .5, -3), (2, .8, 3)];
    for (final (place, across, step) in notes) {
      if (place >= count) continue;
      final centre = Offset(size.width * across, middle + step * space / 2);
      final paint = Paint()..color = place == 0 ? first : others;
      canvas.drawLine(
        centre.translate(radius, 0),
        centre.translate(radius, -stem),
        Paint()
          ..color = paint.color
          ..strokeWidth = (compact ? 2.4 : 4) * scale,
      );
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(-20 * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 2.32,
            height: radius * 1.8,
          ),
          paint,
        )
        ..restore();
      final text = TextPainter(
        text: TextSpan(
          text: '${place + 1}',
          style: TextStyle(
            fontFamily: kTitleFamily,
            fontSize: (compact ? 20 : 36) * scale,
            fontWeight: FontWeight.w800,
            fontVariations: const [FontVariation.weight(800)],
            height: 1,
            color: figure,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, centre.translate(-text.width / 2, -text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(PodiumPainter old) =>
      old.count != count ||
      old.first != first ||
      old.others != others ||
      old.line != line ||
      old.figure != figure ||
      old.compact != compact;
}
