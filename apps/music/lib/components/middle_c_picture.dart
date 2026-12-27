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

import '../theme/cymbra_tokens.dart';

/// A treble staff with one middle C, the picture of the first lesson.
///
/// Drawings: `Refonte-accueil-provisoire-vide-*`.
class MiddleCPicture extends StatelessWidget {
  const MiddleCPicture({super.key, required this.semanticLabel});

  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: semanticLabel,
      child: CustomPaint(
        painter: _MiddleCPainter(
          line: CymbraTokens.staffLine,
          ink: tokens.text,
          note: tokens.rightHand,
        ),
      ),
    );
  }
}

class _MiddleCPainter extends CustomPainter {
  const _MiddleCPainter({
    required this.line,
    required this.ink,
    required this.note,
  });

  final Color line;
  final Color ink;
  final Color note;

  @override
  void paint(Canvas canvas, Size size) {
    // The staff and its ledger line keep the proportions of the drawing.
    final space = math.min(size.height / 12, 10).toDouble();
    final top = size.height / 2 - space * 2.6;
    final staff = Paint()..color = line;
    for (var i = 0; i < 5; i++) {
      final y = top + i * space;
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), staff);
    }
    final clef = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(0xE050),
        style: TextStyle(
          fontFamily: 'Bravura',
          fontSize: space * 4,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Its baseline is the line of G.
    clef.paint(
      canvas,
      Offset(
        22,
        top +
            3 * space -
            clef.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    clef.dispose();
    final centre = Offset(size.width / 2, top + 5 * space);
    canvas.drawLine(
      centre.translate(-space * 1.2, 0),
      centre.translate(space * 1.2, 0),
      Paint()
        ..color = ink
        ..strokeWidth = 1.4,
    );
    final paint = Paint()
      ..color = note
      ..strokeWidth = 1.6;
    canvas
      ..drawLine(
        centre.translate(space * .56, -1),
        centre.translate(space * .56, -space * 3.4),
        paint,
      )
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(-math.pi / 9)
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: space * 1.24,
          height: space * .9,
        ),
        paint,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_MiddleCPainter former) =>
      former.line != line || former.ink != ink || former.note != note;
}
