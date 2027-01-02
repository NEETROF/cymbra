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
import '../theme/cymbra_type.dart';
import 'smufl.dart';

/// The built-in pictures of the lessons: the numbered staff, a clef, a note.
///
/// Drawings: `Refonte-lecon-schema-*`, for the staff and its numbered lines.
/// The other pictures keep the same staff, without the numbers.
class CourseDiagramPainter extends CustomPainter {
  const CourseDiagramPainter({
    required this.id,
    required this.tokens,
    required this.compact,
    required this.spaceName,
  });

  final String id;

  /// Ink colours, see [CymbraTokens.onPaper].
  final CymbraTokens tokens;
  final bool compact;

  /// Name of a space between two lines, from its number.
  final String Function(int number) spaceName;

  @override
  void paint(Canvas canvas, Size size) {
    final numbered = id == 'staff-lines';
    final width = math.min(size.width, compact ? 460.0 : 820.0);
    // The clef goes about a space and a half over the staff and under it.
    final space = math.min(compact ? 26.0 : 64.0, size.height / 7.2);
    canvas.translate((size.width - width) / 2, 0);
    final bottom = size.height / 2 + 1.9 * space;
    final left = numbered ? (compact ? 50.0 : 96.0) : 0.0;
    final line = Paint()
      ..color = tokens.text
      ..strokeWidth = compact ? 2 : 3.4;
    for (var i = 0; i < 5; i++) {
      final y = bottom - i * space;
      canvas.drawLine(Offset(left, y), Offset(width, y), line);
      if (!numbered) continue;
      final disc = Offset(compact ? 18 : 36, y);
      canvas.drawCircle(
        disc,
        math.min(compact ? 11 : 25, space * .46),
        Paint()..color = tokens.accent,
      );
      _paintText(
        canvas,
        '${i + 1}',
        disc,
        CymbraType(tokens).title(
          compact ? TitleSize.s14 : TitleSize.s28,
          weight: FontWeight.w700,
          color: tokens.onAccent,
        ),
        room: space * .7,
      );
      if (i < 4 && !compact) {
        _paintText(
          canvas,
          spaceName(i + 1),
          Offset(width - 10, y - space / 2),
          CymbraType(tokens).text(
            TextSize.s20,
            weight: FontWeight.w600,
            color: tokens.mutedText,
          ),
          room: space * .6,
          atEnd: true,
        );
      }
    }
    final middle = Offset(width / 2, bottom - 2 * space);
    switch (id) {
      case 'staff-lines' || 'treble-clef':
        Smufl.draw(
          canvas,
          Smufl.gClef,
          left + space * .5,
          bottom - space,
          space,
          tokens.text,
        );
      case 'bass-clef':
        Smufl.draw(
          canvas,
          Smufl.fClef,
          left + space * .5,
          bottom - 3 * space,
          space,
          tokens.text,
        );
      case 'note-whole' || 'note-half' || 'note-quarter' || 'note-eighth':
        Smufl.draw(
          canvas,
          switch (id) {
            'note-whole' => Smufl.noteWhole,
            'note-half' => Smufl.noteHalfUp,
            'note-quarter' => Smufl.noteQuarterUp,
            _ => Smufl.note8thUp,
          },
          middle.dx,
          // On the second line, so that the stem stays on the staff.
          bottom - space,
          space,
          tokens.rightHand,
          centerX: true,
        );
    }
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    required double room,
    bool atEnd = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final scale = math.min(1.0, room / painter.height);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    painter.paint(
      canvas,
      Offset(atEnd ? -painter.width : -painter.width / 2, -painter.height / 2),
    );
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(CourseDiagramPainter old) =>
      old.id != id || old.tokens != tokens || old.compact != compact;
}
