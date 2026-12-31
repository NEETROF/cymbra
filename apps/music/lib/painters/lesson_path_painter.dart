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
import 'celebration_motion.dart';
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
    this.glow = 1,
    this.scale = 1,
    this.lift = 0,
    this.ripple,
  });

  /// Centre of the note head.
  final double x;

  /// Half spaces below the top line of the staff: 0 to 8 on it, 10 under it.
  final int line;
  final LessonStage stage;

  /// Draws the eye to this one.
  final bool halo;

  /// How strong the halo is, how big the note is, how far above its place, and
  /// the circle that leaves it: only while it is celebrated.
  final double glow;
  final double scale;
  final double lift;
  final double? ripple;

  @override
  bool operator ==(Object other) =>
      other is LessonNote &&
      other.x == x &&
      other.line == line &&
      other.stage == stage &&
      other.halo == halo &&
      other.glow == glow &&
      other.scale == scale &&
      other.lift == lift &&
      other.ripple == ripple;

  @override
  int get hashCode =>
      Object.hash(x, line, stage, halo, glow, scale, lift, ripple);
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

/// The double bar at the end of a staff, [grown] from the bottom, 0 to 1. The one
/// that ends a whole piece [isFinal] is thick.
typedef ClosingBar = ({double x, double grown, bool isFinal});

/// Lines plucked at [x], [seconds] ago.
typedef PluckedStrings = ({double x, double seconds});

/// Lessons as the notes of a staff: a check when done, hollow when acquired, an
/// arrow on the next.
///
/// Drawings: `Refonte-parcours-*`, `Refonte-lecon-finie-*`,
/// `Refonte-test-resultat-*`, `Refonte-chapitre-fini-*`.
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
    this.strings,
    this.closing,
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

  /// Null when the lines are still.
  final PluckedStrings? strings;
  final ClosingBar? closing;

  double _y(num line) => top + line * space / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = tokens.line
      ..strokeWidth = space > 20 ? 1.6 : 1.2;
    if (staff) {
      for (var i = 0; i <= 8; i += 2) {
        _paintLine(canvas, size.width, i, line);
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
    if (closing case final closing?) _paintClosing(canvas, closing);
    for (final note in notes) {
      _paintNote(canvas, note, line);
    }
  }

  void _paintLine(Canvas canvas, double width, int line, Paint paint) {
    final from = Offset(margin, _y(line));
    final length = width - 2 * margin;
    final plucked = strings;
    if (plucked == null) {
      canvas.drawLine(from, from.translate(length, 0), paint);
      return;
    }
    const steps = 80;
    final path = Path()..moveTo(from.dx, from.dy);
    for (var i = 1; i <= steps; i++) {
      final offset = stringOffset(
        along: i / steps,
        at: (plucked.x - margin) / length,
        seconds: plucked.seconds,
        string: line ~/ 2,
      );
      path.lineTo(
        from.dx + length * i / steps,
        from.dy + offset * space * .62 * (1 - .12 * (line ~/ 2 - 2).abs()),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = paint.strokeWidth
        ..color = paint.color,
    );
  }

  void _paintClosing(Canvas canvas, ClosingBar bar) {
    if (bar.grown <= 0) return;
    final bottom = _y(8);
    final height = 4 * space * bar.grown;
    final paint = Paint()..color = tokens.text;
    void stroke(double left, double width) => canvas.drawRect(
      Rect.fromLTWH(left, bottom - height, width, height),
      paint,
    );
    final thin = space * .12;
    stroke(bar.x, thin);
    stroke(
      bar.x + space * (bar.isFinal ? .34 : .38),
      bar.isFinal ? space * .38 : thin,
    );
  }

  /// The circle that leaves a note.
  void _paintRipple(Canvas canvas, Offset centre, double share) {
    final grown = Curves.easeOutCubic.transform(share);
    canvas.drawOval(
      Rect.fromCenter(
        center: centre,
        width: 2 * radius * (1.2 + 2.6 * grown),
        height: 2 * radius * (1.1 + 2.4 * grown),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = space * .16
        ..color = tokens.success.withValues(alpha: .55 * (1 - share)),
    );
  }

  void _paintNote(Canvas canvas, LessonNote note, Paint ledger) {
    final centre = Offset(note.x, _y(note.line) - note.lift);
    if (note.ripple case final share?) _paintRipple(canvas, centre, share);
    // Without a detour while it is still: rounding would move its edges.
    if (note.scale == 1) return _paintStill(canvas, note, centre, ledger);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(note.scale)
      ..translate(-centre.dx, -centre.dy);
    _paintStill(canvas, note, centre, ledger);
    canvas.restore();
  }

  void _paintStill(
    Canvas canvas,
    LessonNote note,
    Offset centre,
    Paint ledger,
  ) {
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
          // Smaller on a phone, clear of the name under it.
          width: radius * (radius > 20 ? 3.8 : 3.2),
          height: radius * (radius > 20 ? 3.4 : 2.7),
        ),
        Paint()..color = color.withValues(alpha: .2 * note.glow),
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
      old.margin != margin ||
      old.strings != strings ||
      old.closing != closing;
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
