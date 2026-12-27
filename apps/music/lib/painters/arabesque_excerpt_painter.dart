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

import 'smufl.dart';

/// Colours of [ArabesqueExcerptPainter].
typedef ArabesqueColors = ({
  Color staff,
  Color barline,

  /// Clefs, key, metre, rests, marks.
  Color ink,
  Color mutedInk,

  /// Stems, beams and slurs.
  Color stem,
  Color rightHand,
  Color leftHand,
});

/// The first bars of Debussy's Arabesque No. 1 on two staves: a picture that
/// welcomes the player, not a score to read.
///
/// Positions are in staff spaces from the top line of the upper staff, read from
/// the drawing. Everything after the metre stretches with the width.
///
/// Drawings: `Refonte-connexion-texte-*`.
class ArabesqueExcerptPainter extends CustomPainter {
  const ArabesqueExcerptPainter({
    required this.space,
    required this.colors,
    required this.textStyle,
  });

  /// Wished distance between two staff lines; smaller when the height is short.
  final double space;
  final ArabesqueColors colors;

  /// Style of the tempo mark, without its colour.
  final TextStyle textStyle;

  /// Staff spaces above the upper staff and in all, marks included.
  static const _above = 4.8;
  static const _total = 24.6;

  /// Where the notes start, and where the drawn excerpt ends.
  static const _notesStart = 10.9;
  static const _drawnEnd = 83.6;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = space * _total > size.height ? size.height / _total : space;
    _Engraving(canvas, size, s, colors, textStyle).draw();
  }

  @override
  bool shouldRepaint(ArabesqueExcerptPainter old) =>
      old.space != space || old.colors != colors || old.textStyle != textStyle;
}

/// Notes tied by one beam. `down` means that the stems go down to it.
typedef _Group = ({
  bool right,
  bool down,
  double beam,
  List<(double, double)> notes,
});

const List<_Group> _groups = [
  (
    right: true,
    down: true,
    beam: 5.17,
    notes: [(16.64, 1.5), (18.53, .5), (20.47, 0)],
  ),
  (
    right: true,
    down: true,
    beam: 5.67,
    notes: [(22.36, -.5), (24.25, 1), (26.14, 2)],
  ),
  (
    right: false,
    down: false,
    beam: 10.83,
    notes: [(10.92, 17), (12.86, 16), (14.75, 14.5)],
  ),
  (
    right: false,
    down: false,
    beam: 11.33,
    notes: [(28.09, 15), (29.98, 16.5), (31.92, 17.5)],
  ),
  (
    right: true,
    down: true,
    beam: 6.17,
    notes: [(41.09, 2.5), (42.98, 1.5), (44.87, 1)],
  ),
  (
    right: true,
    down: true,
    beam: 6.67,
    notes: [(46.81, .5), (48.7, 2), (50.65, 3)],
  ),
  (
    right: false,
    down: false,
    beam: 11.83,
    notes: [(35.37, 18), (37.31, 17), (39.2, 15.5)],
  ),
  (
    right: false,
    down: false,
    beam: 12.33,
    notes: [(52.54, 16), (54.43, 17.5), (56.37, 18.5)],
  ),
  (
    right: true,
    down: true,
    beam: 7.17,
    notes: [(66.87, 1.5), (68.6, 3.5), (70.37, 2.5)],
  ),
  (
    right: true,
    down: true,
    beam: 7.17,
    notes: [(77.43, 1.5), (79.15, 3.5), (80.93, 2.5)],
  ),
  (
    right: false,
    down: false,
    beam: 7.33,
    notes: [(61.59, 13), (63.37, 12), (65.09, 11)],
  ),
  (
    right: false,
    down: false,
    beam: 7.33,
    notes: [(72.15, 13.5), (73.93, 12), (75.65, 11)],
  ),
];

/// The "p" (play softly) of the music font.
const _piano = '\u{E520}';

/// Quarter notes written over the beamed ones: x, y, end of the stem.
const _quarters = [
  (right: true, x: 66.87, y: 1.5, end: -2.17),
  (right: true, x: 77.43, y: 1.5, end: -2.17),
  (right: true, x: 72.15, y: 0.0, end: -3.67),
  (right: true, x: 72.15, y: 2.5, end: 6.17),
  (right: false, x: 61.59, y: 13.0, end: 16.75),
  (right: false, x: 66.87, y: 11.0, end: 7.5),
  (right: false, x: 72.15, y: 13.5, end: 17.25),
  (right: false, x: 77.43, y: 11.0, end: 7.5),
];

const List<(double, double)> _ledgers = [
  (10.92, 17), (31.92, 17), (35.37, 17), (35.37, 18), (37.31, 17), //
  (54.43, 17), (56.37, 17), (56.37, 18), (65.09, 11), (66.87, 11),
  (75.65, 11), (77.43, 11),
];

const List<(double, double)> _rests = [
  (10.92, 2), (28.09, 2), (35.37, 2), (52.54, 2), (61.54, 2), //
  (16.64, 14), (22.36, 14), (41.09, 14), (46.81, 14),
];

/// Slurs and ties: start, control point, end.
const List<List<(double, double)>> _slurs = [
  [(10.92, 17), (21.42, 5.75), (31.92, 17.5)],
  [(35.37, 18), (45.87, 6.75), (56.37, 18.5)],
  [(70.71, 2.83), (71.26, 3.33), (71.82, 2.83)],
  [(65.37, 11.33), (65.98, 11.83), (66.59, 11.33)],
  [(75.93, 11.33), (76.54, 11.83), (77.15, 11.33)],
];

class _Engraving {
  _Engraving(this.canvas, this.size, this.s, this.colors, this.textStyle);

  final Canvas canvas;
  final Size size;
  final double s;
  final ArabesqueColors colors;
  final TextStyle textStyle;

  late final double _stretch =
      (size.width / s - ArabesqueExcerptPainter._notesStart) /
      (ArabesqueExcerptPainter._drawnEnd - ArabesqueExcerptPainter._notesStart);

  double x(double at) {
    const start = ArabesqueExcerptPainter._notesStart;
    return s * (at <= start ? at : start + (at - start) * _stretch);
  }

  double y(double at) => (at + ArabesqueExcerptPainter._above) * s;

  void draw() {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    _staves();
    for (final (at, line) in _ledgers) {
      _line(
        Offset(x(at) - s, y(line)),
        Offset(x(at) + s, y(line)),
        colors.staff,
        1,
      );
    }
    _groups.forEach(_group);
    for (final q in _quarters) {
      final stem = x(q.x) + (q.end < q.y ? .55 : -.55) * s;
      _line(Offset(stem, y(q.y)), Offset(stem, y(q.end)), colors.stem, _stem);
      _head(q.x, q.y, right: q.right);
    }
    for (final (at, line) in _rests) {
      _glyph(Smufl.restQuarter, at, line, centre: true);
    }
    final slur = Paint()
      ..color = colors.stem
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final points in _slurs) {
      final [from, control, to] = [
        for (final (a, b) in points) Offset(x(a), y(b)),
      ];
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy),
        slur,
      );
    }
    _glyph(Smufl.fClef, 59.12, 13, scale: .79);
    _glyph(_piano, 10.92, 6.33, scale: .75);
    final tempo = TextPainter(
      text: TextSpan(
        text: 'Andantino con moto',
        style: textStyle.apply(color: colors.mutedInk),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tempo.paint(canvas, Offset(x(10.92), y(-1.67) - tempo.height * .75));
    canvas.restore();
  }

  double get _stem => (s * .12).clamp(.5, 1.2);

  void _staves() {
    for (final top in const [0.0, 12.0]) {
      for (var i = 0; i < 5; i++) {
        final at = y(top + i);
        _line(Offset(x(.67), at), Offset(size.width, at), colors.staff, 1);
      }
      _glyph(Smufl.gClef, .67, top + 3);
      // Four sharps, then the metre.
      for (final (at, line) in const [
        (3.08, 0.0),
        (4.05, 1.5),
        (5.02, -.5),
        (5.98, 1.0),
      ]) {
        _glyph(Smufl.accidentalSharp, at, top + line);
      }
      _glyph(Smufl.timeSigDigit(4), 7.25, top + 1);
      _glyph(Smufl.timeSigDigit(4), 7.25, top + 3);
    }
    for (final at in const [34.76, 59.2, ArabesqueExcerptPainter._drawnEnd]) {
      _line(Offset(x(at), y(0)), Offset(x(at), y(16)), colors.barline, _stem);
    }
  }

  void _group(_Group group) {
    final side = (group.down ? -.58 : .58) * s;
    final stems = [for (final (at, _) in group.notes) x(at) + side];
    for (final (i, (_, line)) in group.notes.indexed) {
      _line(
        Offset(stems[i], y(line)),
        Offset(stems[i], y(group.beam)),
        colors.stem,
        _stem,
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(
        stems.first - _stem / 2,
        y(group.beam - .25),
        stems.last + _stem / 2,
        y(group.beam + .25),
      ),
      Paint()..color = colors.stem,
    );
    for (final (at, line) in group.notes) {
      _head(at, line, right: group.right);
    }
    Smufl.draw(
      canvas,
      Smufl.tupletNumber(3),
      (stems.first + stems.last) / 2,
      y(group.beam + (group.down ? 1.75 : -.83)),
      s * .56,
      colors.ink,
      centerX: true,
    );
  }

  void _head(double at, double line, {required bool right}) {
    canvas
      ..save()
      ..translate(x(at), y(line))
      ..rotate(-.35)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: s * 1.32, height: s * .94),
        Paint()..color = right ? colors.rightHand : colors.leftHand,
      )
      ..restore();
  }

  void _glyph(
    String glyph,
    double at,
    double line, {
    double scale = 1,
    bool centre = false,
  }) => Smufl.draw(
    canvas,
    glyph,
    x(at),
    y(line),
    s * scale,
    colors.ink,
    centerX: centre,
  );

  void _line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = width,
  );
}
