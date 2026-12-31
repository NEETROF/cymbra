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

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../theme/cymbra_tokens.dart';
import 'smufl.dart';

/// Where a lesson stands for the player.
enum LessonStage {
  done,

  /// Known before the path was started: not done, not to do either.
  acquired,
  next,
  later,
}

/// One lesson, drawn as a note.
@immutable
class LessonNote {
  const LessonNote({
    required this.x,
    required this.line,
    required this.stage,
    this.halo = false,
  });

  /// Centre of the note head.
  final double x;

  /// Half spaces below the top line of the staff: 0 to 8 on it, 10 under it.
  final int line;
  final LessonStage stage;

  /// Draws the eye to this one.
  final bool halo;

  @override
  bool operator ==(Object other) =>
      other is LessonNote &&
      other.x == x &&
      other.line == line &&
      other.stage == stage &&
      other.halo == halo;

  @override
  int get hashCode => Object.hash(x, line, stage, halo);
}

/// Where the lessons of a unit sit on the staff: a tune that goes up, another
/// for every other unit. Only a decoration, so it says nothing of a lesson.
int lessonLine({required int unit, required int lesson}) {
  const tunes = [
    [10, 8, 6, 5, 4, 2, 3],
    [8, 6, 4, 5, 3, 2, 1],
  ];
  return tunes[unit % 2][lesson % 7];
}

/// Lessons as the notes of a staff: a check when done, hollow when acquired, an
/// arrow on the next.
///
/// Drawings: `Refonte-parcours-*`, `Refonte-lecon-finie-*`,
/// `Refonte-test-resultat-*`.
class LessonPathPainter extends CustomPainter {
  const LessonPathPainter({
    required this.tokens,
    required this.notes,
    required this.top,
    required this.space,
    required this.radius,
    this.bars = const [],
    this.staff = false,
    this.clef,
    this.clefLeft = 4,
    this.margin = 0,
    this.stem,
    this.emptyHead,
  });

  final CymbraTokens tokens;
  final List<LessonNote> notes;

  /// Height of the top line, and distance between two lines.
  final double top;
  final double space;
  final double radius;

  /// Where a unit ends.
  final List<double> bars;

  /// Whether to draw the five lines, up to [margin] of each side.
  final bool staff;
  final double margin;

  /// Colour of the clef, when there is one.
  final Color? clef;
  final double clefLeft;
  final double? stem;

  /// Inside of a lesson that is not done.
  final Color? emptyHead;

  double _y(num line) => top + line * space / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = tokens.line
      ..strokeWidth = space > 20 ? 1.6 : 1.2;
    if (staff) {
      for (var i = 0; i <= 8; i += 2) {
        canvas.drawLine(
          Offset(margin, _y(i)),
          Offset(size.width - margin, _y(i)),
          line,
        );
      }
    }
    if (clef case final color?) {
      Smufl.draw(canvas, Smufl.gClef, clefLeft, _y(6), space, color);
    }
    for (final x in bars) {
      canvas.drawLine(
        Offset(x, _y(0)),
        Offset(x, _y(8)),
        Paint()
          ..color = tokens.mutedText
          ..strokeWidth = 2,
      );
    }
    for (final note in notes) {
      _paintNote(canvas, note, line);
    }
  }

  void _paintNote(Canvas canvas, LessonNote note, Paint ledger) {
    final centre = Offset(note.x, _y(note.line));
    final hollow =
        note.stage == LessonStage.later || note.stage == LessonStage.acquired;
    final color = switch (note.stage) {
      LessonStage.done || LessonStage.acquired => tokens.success,
      LessonStage.next => tokens.accent,
      LessonStage.later => tokens.mutedText,
    };
    for (var l = 10; l <= note.line; l += 2) {
      canvas.drawLine(
        Offset(note.x - radius * 1.5, _y(l)),
        Offset(note.x + radius * 1.5, _y(l)),
        ledger,
      );
    }
    if (note.halo) {
      canvas.drawOval(
        Rect.fromCenter(
          center: centre,
          width: radius * 3.8,
          height: radius * 3.4,
        ),
        Paint()..color = color.withValues(alpha: .2),
      );
    }
    final up = note.line > 4;
    final stemX = note.x + (up ? 1 : -1) * radius * .98;
    canvas.drawLine(
      Offset(stemX, centre.dy),
      Offset(stemX, centre.dy + (up ? -1 : 1) * (stem ?? space * 2.9)),
      Paint()
        ..color = color
        ..strokeWidth = radius > 20 ? 3 : 2,
    );
    final head = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 2.24,
      height: radius * 1.74,
    );
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(-20 * 3.14159 / 180)
      ..drawOval(
        head,
        Paint()..color = hollow ? emptyHead ?? tokens.raised : color,
      );
    if (hollow) {
      canvas.drawOval(
        head,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }
    canvas.restore();
    if (note.stage != LessonStage.later) {
      final icon = note.stage == LessonStage.next
          ? Icons.play_arrow
          : Icons.check;
      final glyph = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            fontSize: radius * 1.05,
            height: 1,
            color: hollow ? color : tokens.onAccent,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      glyph.paint(canvas, centre - glyph.size.center(Offset.zero));
      glyph.dispose();
    }
  }

  @override
  bool shouldRepaint(LessonPathPainter old) =>
      old.tokens != tokens ||
      !listEquals(old.notes, notes) ||
      !listEquals(old.bars, bars) ||
      old.top != top ||
      old.space != space ||
      old.radius != radius ||
      old.staff != staff ||
      old.clef != clef ||
      old.margin != margin;
}

/// Five quiet lines behind a text or a round button. With a [gap], they leave
/// a hole of that radius in the middle.
///
/// Drawings: `Refonte-lecon-texte-*`, `Refonte-lecon-oreille-*`.
class QuietStaffPainter extends CustomPainter {
  const QuietStaffPainter({
    required this.color,
    required this.space,
    this.gap = 0,
  });

  final Color color;
  final double space;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4;
    final middle = size.width / 2;
    for (var i = -2; i <= 2; i++) {
      final y = size.height / 2 + i * space;
      canvas
        ..drawLine(Offset(0, y), Offset(middle - gap, y), paint)
        ..drawLine(Offset(middle + gap, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(QuietStaffPainter old) =>
      old.color != color || old.space != space || old.gap != gap;
}
