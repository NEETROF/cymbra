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
import 'package:flutter/rendering.dart';

import 'smufl.dart';

/// A clef and four notes going up a staff, or four strokes for the drums.
class RisingNotesPainter extends CustomPainter {
  const RisingNotesPainter({
    required this.drums,
    required this.line,
    required this.ink,
    required this.notes,
  });

  final bool drums;
  final Color line;
  final Color ink;
  final Color notes;

  @override
  void paint(Canvas canvas, Size size) {
    final space = size.height / 9;
    final top = size.height / 2 - space * 1.2;
    final staff = Paint()
      ..color = line
      ..strokeWidth = 1.2;
    for (var i = 0; i < 5; i++) {
      final y = top + i * space;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), staff);
    }
    void glyph(String text, Offset origin, Color color) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: Smufl.fontFamily,
            fontSize: space * 4,
            height: 1,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final baseline = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      painter
        ..paint(canvas, origin - Offset(0, baseline))
        ..dispose();
    }

    glyph(
      drums ? Smufl.percussionClef : Smufl.gClef,
      Offset(space * .3, top + (drums ? 2 : 3) * space),
      ink,
    );
    final stem = Paint()
      ..color = drums ? ink : notes
      ..strokeWidth = space * (drums ? .09 : .16);
    for (var i = 0; i < 4; i++) {
      final x = size.width * (.34 + .166 * i);
      final y = top + (drums ? -.5 : 3.5 - i) * space;
      glyph(
        drums ? Smufl.noteheadXBlack : Smufl.noteheadBlack,
        Offset(x, y),
        notes,
      );
      final right = x + space * 1.1;
      canvas.drawLine(
        Offset(right, y - space * .15),
        Offset(right, y - space * (drums ? 2.4 : 3.3)),
        stem,
      );
    }
  }

  @override
  bool shouldRepaint(RisingNotesPainter old) =>
      old.drums != drums ||
      old.line != line ||
      old.ink != ink ||
      old.notes != notes;
}
