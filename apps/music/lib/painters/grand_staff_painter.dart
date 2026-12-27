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

import 'smufl.dart';

/// Both staves of the piano with one note on them, or none (`gstaff` in
/// `design/music/generator/new.mjs`).
class GrandStaffPainter extends CustomPainter {
  const GrandStaffPainter({
    required this.space,
    required this.ink,
    required this.noteColor,
    this.note,
  });

  /// Between two lines.
  final double space;
  final Color ink;
  final Color noteColor;

  /// Its step counted from C0 by white keys, and its alteration.
  final ({int step, int alter})? note;

  static const _line = Color(0xFFB9AE9C);
  static const _bar = Color(0xFF8D8478);

  /// Steps of the top lines: F5 and A3.
  static const _trebleTop = 38;
  static const _bassTop = 26;

  /// Middle C and above go on the upper staff.
  static const _middle = 28;

  /// From the middle of the drawing to the top line of each staff, in spaces.
  static const _treble = -6.2;
  static const _bass = 2.2;

  @override
  void paint(Canvas canvas, Size size) {
    final note = this.note;
    final upper = note == null || note.step >= _middle;
    final fromTop = note == null
        ? 0
        : (upper ? _trebleTop : _bassTop) - note.step;
    final at = (upper ? _treble : _bass) + fromTop / 2;
    // A very low or very high note makes the whole drawing smaller, never cut.
    final reach = math.max(6.2, at.abs()) + 1;
    final sp = math.min(space, size.height / 2 / reach);
    final middle = size.height / 2;
    final left = sp;
    final right = size.width - sp;
    final lines = Paint()
      ..color = _line
      ..strokeWidth = 1.4;
    for (final top in [_treble, _bass]) {
      for (var i = 0; i < 5; i++) {
        final y = middle + (top + i) * sp;
        canvas.drawLine(Offset(left, y), Offset(right, y), lines);
      }
    }
    canvas.drawLine(
      Offset(left, middle + _treble * sp),
      Offset(left, middle + (_bass + 4) * sp),
      Paint()
        ..color = _bar
        ..strokeWidth = 2,
    );
    _glyph(canvas, Smufl.gClef, sp * 1.5, middle + (_treble + 3) * sp, sp, ink);
    _glyph(canvas, Smufl.fClef, sp * 1.5, middle + (_bass + 1) * sp, sp, ink);
    if (note == null) return;

    final x = size.width * .62;
    final y = middle + at * sp;
    final head = sp * .59;
    final top = upper ? _treble : _bass;
    // Ledger lines, from the staff to the note.
    for (var l = top - 1; l >= at - .01; l--) {
      _ledger(canvas, x, middle + l * sp, sp);
    }
    for (var l = top + 5; l <= at + .01; l++) {
      _ledger(canvas, x, middle + l * sp, sp);
    }
    canvas.drawCircle(
      Offset(x, y),
      sp * 2.1,
      Paint()..color = noteColor.withValues(alpha: .16),
    );
    _glyph(canvas, Smufl.noteheadBlack, x - head, y, sp, noteColor);
    if (note.alter != 0) {
      _glyph(
        canvas,
        note.alter > 0 ? Smufl.accidentalSharp : Smufl.accidentalFlat,
        x - head - sp * 1.25,
        y,
        sp,
        noteColor,
      );
    }
    final up = fromTop > 4;
    final stem = up ? x + sp * .56 : x - sp * .56;
    canvas.drawLine(
      Offset(stem, up ? y - sp * .15 : y + sp * .15),
      Offset(stem, up ? y - sp * 3.5 : y + sp * 3.5),
      Paint()
        ..color = noteColor
        ..strokeWidth = math.max(1.6, sp * .12),
    );
  }

  void _ledger(Canvas canvas, double x, double y, double sp) => canvas.drawLine(
    Offset(x - sp, y),
    Offset(x + sp, y),
    Paint()
      ..color = _bar
      ..strokeWidth = 1.6,
  );

  /// Puts [glyph]'s origin, which is on its baseline, at ([x], [y]).
  void _glyph(
    Canvas canvas,
    String glyph,
    double x,
    double y,
    double sp,
    Color color,
  ) {
    final text = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: Smufl.fontFamily,
          fontSize: 4 * sp,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    text
      ..paint(canvas, Offset(x, y - baseline))
      ..dispose();
  }

  @override
  bool shouldRepaint(GrandStaffPainter old) =>
      old.space != space ||
      old.ink != ink ||
      old.noteColor != noteColor ||
      old.note != note;
}
