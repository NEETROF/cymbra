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

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/material.dart';

import '../courses/lesson_rhythm.dart';
import '../state/note_label.dart' show FigureToken, NoteFigure;
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'smufl.dart';

/// A rhythm above its beats, one box per beat, the current one lit.
///
/// Drawings: `Refonte-lecon-rythme-*`.
class RhythmBarPainter extends CustomPainter {
  RhythmBarPainter({
    required this.tokens,
    required this.compact,
    required this.pattern,
    required this.beats,
    required this.beatType,
    required this.beat,
    this.verdict = const [],
    this.judged = false,
  }) : super(repaint: beat);

  /// Ink colours, see [CymbraTokens.onPaper].
  final CymbraTokens tokens;
  final bool compact;
  final List<RhythmFigure> pattern;

  /// Beats in a bar, and the note that makes one.
  final int beats;
  final int beatType;

  /// The beat being played, or a negative number when nothing plays.
  final ValueListenable<int> beat;

  /// Per note to tap, whether it was. With [judged], the others are missed;
  /// without, they are still to come.
  final List<bool> verdict;
  final bool judged;

  int get _cells {
    final played = pattern.fold(0.0, (sum, f) => sum + f.beats(beatType));
    return math.max(beats, ((played / beats) - .001).ceil() * beats);
  }

  /// The glyph of a note with its stem, or of a rest, with its dots.
  static String glyphOf(RhythmFigure figure) {
    if (!figure.rest) {
      return FigureToken(figure.figure, figure.dots).glyphWithDots;
    }
    final rest = switch (figure.figure) {
      NoteFigure.whole => Smufl.restWhole,
      NoteFigure.half => Smufl.restHalf,
      NoteFigure.eighth => Smufl.rest8th,
      NoteFigure.sixteenth => Smufl.rest16th,
      _ => Smufl.restQuarter,
    };
    return rest + Smufl.augmentationDot * figure.dots;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // A short paper draws the whole smaller; the beats keep all the width.
    final scale = math.min(1.0, size.height / (compact ? 116 : 230));
    if (scale <= 0) return;
    canvas
      ..save()
      ..scale(scale);
    _paint(canvas, size / scale);
    canvas.restore();
  }

  void _paint(Canvas canvas, Size size) {
    final cells = _cells;
    final cell = size.width / cells;
    final boxHeight = math.min(compact ? 40.0 : 72.0, size.height * .3);
    final gap = compact ? 18.0 : 34.0;
    final crossRoom = compact ? 20.0 : 34.0;
    // A quarter note is about 3.5 spaces high.
    final space = math.min(
      compact ? 14.0 : 28.0,
      (size.height - boxHeight - gap - crossRoom) / 3.6,
    );
    final height = crossRoom + 3.6 * space + gap + boxHeight;
    final top = (size.height - height) / 2;
    final base = top + crossRoom + 3.6 * space;

    _paintNotes(
      canvas,
      cell: cell,
      base: base,
      space: space,
      crossY: top + crossRoom * .4,
    );
    for (var i = 0; i < cells; i++) {
      final box = Rect.fromLTWH(i * cell + 4, base + gap, cell - 8, boxHeight);
      if (i > 0 && i % beats == 0) {
        canvas.drawLine(
          Offset(i * cell, base - 3.5 * space),
          Offset(i * cell, box.bottom),
          Paint()
            ..color = CymbraTokens.staffLine
            ..strokeWidth = 2,
        );
      }
      _paintBeat(canvas, i, box);
    }
  }

  /// The rhythm, standing on [base].
  void _paintNotes(
    Canvas canvas, {
    required double cell,
    required double base,
    required double space,
    required double crossY,
  }) {
    var start = 0.0;
    var tap = 0;
    for (final figure in pattern) {
      final length = figure.beats(beatType);
      final x = (start + math.min(length, 1) / 2) * cell;
      final color = figure.rest ? tokens.mutedText : _colorOfTap(tap);
      Smufl.draw(
        canvas,
        glyphOf(figure),
        x,
        // A rest is centred on its origin, a note stands on it.
        figure.rest ? base - 1.6 * space : base,
        space,
        color,
        centerX: true,
      );
      if (!figure.rest) {
        if (judged && !_hit(tap)) _paintCross(canvas, Offset(x, crossY), color);
        tap++;
      }
      start += length;
    }
  }

  bool _hit(int tap) => tap < verdict.length && verdict[tap];

  Color _colorOfTap(int tap) {
    if (_hit(tap)) return tokens.success;
    return judged ? tokens.error : tokens.rightHand;
  }

  void _paintBeat(Canvas canvas, int i, Rect box) {
    final lit = i == beat.value;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(compact ? 12 : 20)),
      Paint()..color = lit ? tokens.accent : tokens.accentSoft,
    );
    _paintText(
      canvas,
      '${i % beats + 1}',
      box.center,
      CymbraType(tokens).title(
        compact ? TitleSize.s18 : TitleSize.s30,
        weight: FontWeight.w700,
        color: lit ? tokens.onAccent : tokens.mutedText,
      ),
      room: box.width - 4,
    );
  }

  void _paintCross(Canvas canvas, Offset centre, Color color) => _paintText(
    canvas,
    String.fromCharCode(Icons.close.codePoint),
    centre,
    TextStyle(
      fontFamily: Icons.close.fontFamily,
      fontSize: compact ? 18 : 30,
      color: color,
      height: 1,
    ),
  );

  void _paintText(
    Canvas canvas,
    String text,
    Offset centre,
    TextStyle style, {
    double room = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final scale = math.min(1.0, room / painter.width);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale);
    painter.paint(canvas, -painter.size.center(Offset.zero));
    canvas.restore();
    painter.dispose();
  }

  @override
  bool shouldRepaint(RhythmBarPainter old) =>
      old.tokens != tokens ||
      old.compact != compact ||
      !listEquals(old.pattern, pattern) ||
      old.beats != beats ||
      old.beatType != beatType ||
      old.beat != beat ||
      !listEquals(old.verdict, verdict) ||
      old.judged != judged;
}
